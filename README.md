# snowflake-dbt-medallion

An end-to-end ELT pipeline on **Snowflake + dbt** using the **medallion architecture**:

```
 CSV files ─► RAW_STAGE ─► BRONZE ──────► SILVER ──────────► GOLD ──────────► Power BI
             (landing)    raw, as-is     clean, typed,      star schema:
                          all VARCHAR    de-duplicated      fct_sales + dims
             └─ COPY INTO (SP_LOAD_BRONZE) ─┘└──────── dbt (Projects on Snowflake) ───────┘
             └──────────────── scheduled daily with Snowflake TASKS ──────────────────────┘
```

## The three layers, in Power BI terms

| Layer | What it holds | Built by | Power BI analogy |
|---|---|---|---|
| **Bronze** | Data exactly as it arrived, plus audit columns (`_source_file`, `_loaded_at`). Every column is `VARCHAR`. | Snowflake `COPY INTO` | The source files you point **Get Data** at |
| **Silver** | Trimmed, typed, de-duplicated, valid rows. One row per business key. | dbt models `silver_*` | **Power Query** steps: Trim, Change Type, Replace Values, Remove Duplicates |
| **Gold** | Star schema for reporting: `fct_sales`, `dim_customers`, `dim_products`, `dim_date` | dbt models `fct_*`, `dim_*` | Your **model view**: fact + dimension tables + date table |

Some other comparisons:

| Power BI | Here |
|---|---|
| Query dependencies view | dbt **DAG** (lineage), built from `ref()` and `source()` |
| Incremental refresh | `silver_orders` is an **incremental** model |
| Checking "does this look right?" | dbt **tests** (34 of them) |
| Scheduled refresh in the Service | Snowflake **tasks** |
| Desktop file vs published dataset | `dev` target (`DEV_SILVER`, `DEV_GOLD`) vs `prod` target (`SILVER`, `GOLD`) |

## Repo layout

```
data/
  day1/   customers, products, orders, order_items      ← first load
  day2/   orders_day2, order_items_day2                 ← next day: 40 new orders + order 1015 changed
snowflake/
  01_setup.sql                   role, warehouse, database, BRONZE/SILVER/GOLD/ORCHESTRATION schemas
  02_bronze_stage_and_tables.sql file format, stage, bronze tables
  03_load_bronze.sql             SP_LOAD_BRONZE() procedure + first load + checks
  04_git_integration.sql         lets Snowflake read your GitHub repos
  05_load_day2.sql               simulate the next day's load
  06_schedule_pipeline.sql       task chain: load bronze ► dbt build (prod)
  07_connect_claude.sql          optional: let Claude query MEDALLION_DB (read-only)
  99_cleanup.sql                 remove everything
medallion_dbt/                   the dbt project
  dbt_project.yml  profiles.yml
  macros/generate_schema_name.sql
  models/bronze/   sources only (dbt reads bronze, it doesn't build it)
  models/silver/   silver_customers, silver_products, silver_orders (incremental), silver_order_items
  models/gold/     fct_sales, dim_customers, dim_products, dim_date
  tests/           a custom (singular) test
```

The sample data is **messy on purpose**, so that Silver has real work to do. It has:
- emails in upper case with extra spaces, and some customers with no country
- names in the wrong case, and dates in two formats (`2025-10-09` and `09/03/2026`)
- an exact duplicate customer row, and categories like `electronics `
- prices written as `"2,499.00"`, and `is_active` written as `Y`/`yes`/`true`/`1`
- statuses like `Completed` / `COMPLETED` / `Shipped `
- an order line with quantity **0**

---

## Step-by-step

### Step 1 — Create the GitHub repo
1. On GitHub, click **+ ► New repository**. Name it `snowflake-dbt-medallion`, set it to **Public**, and **don't** tick "Add a README". Click **Create repository**.
2. On the empty repo page, click the **uploading an existing file** link.
3. Unzip the project on your computer and open the `snowflake-dbt-medallion` folder. Select **everything inside it**, including `.gitignore`, and drag it onto the page. Then click **Commit changes**.
   > On Windows, `.gitignore` may be hidden. In File Explorer, choose **View ► Show ► Hidden items**.
4. Check that the repo shows `data/`, `snowflake/`, `medallion_dbt/`, `.gitignore` and `README.md` at the top level.

<details><summary>Prefer the command line? (Git Bash / VS Code terminal)</summary>

```bash
cd snowflake-dbt-medallion
git init -b main
git add .
git commit -m "Medallion ETL starter: bronze load, dbt silver + gold"
git remote add origin https://github.com/Dhanyakandasamy/snowflake-dbt-medallion.git
git push -u origin main
```
</details>

### Step 2 — Set up Snowflake (role, warehouse, database, schemas)
In Snowsight, open **Projects ► Workspaces** (or a SQL worksheet). Paste in `snowflake/01_setup.sql` and **Run All**. You need the ACCOUNTADMIN role for this.

You now have the role `MEDALLION_ROLE`, the warehouse `MEDALLION_WH`, and the database `MEDALLION_DB`. The database has the schemas `BRONZE`, `SILVER`, `GOLD` and `ORCHESTRATION`.

### Step 3 — Create the Bronze landing zone
Run `snowflake/02_bronze_stage_and_tables.sql`. It creates:
- `CSV_FORMAT`, which tells Snowflake how to read the files
- `RAW_STAGE`, the folder inside Snowflake that you upload files to
- the 4 bronze tables

> **Why is every bronze column `VARCHAR`?** So that a bad value like `"2,499.00"` or `09/03/2026` can never make the load fail. Bronze stores the data as it arrived, and Silver fixes the types.

### Step 4 — Put the data in (Extract + Load → Bronze)
1. In Snowsight, go to **Catalog ► Database Explorer ► MEDALLION_DB ► BRONZE ► Stages ► RAW_STAGE**.
2. Click **+ Files** (top right) and upload the **4 files from `data/day1/`**. Menu names vary a little between Snowsight versions. You're looking for "upload files to stage".
3. Open `snowflake/03_load_bronze.sql` and run it **top to bottom**. It:
   - `LIST`s the stage and previews a file *before* loading it (`$1`, `$2` are the columns),
   - creates `ORCHESTRATION.SP_LOAD_BRONZE()`, which runs one `COPY INTO` per table and adds the audit columns,
   - calls the procedure, then shows the messy raw values and the load history.

**Expected:** customers **51**, products **20**, orders **200**, order_items **515**.

The last `CALL` in the script loads nothing new. That's because `COPY INTO` remembers which files it has already loaded, so it's always safe to re-run.

<details><summary>Other ways to get files into a stage (for later)</summary>

- **Snowflake CLI:** `snow stage copy data/day1/ @MEDALLION_DB.BRONZE.RAW_STAGE`
- **SnowSQL:** `PUT file://C:/path/data/day1/*.csv @MEDALLION_DB.BRONZE.RAW_STAGE;`
- **In real projects:** files land in **S3** and Snowflake reads them through an *external stage*. Snowpipe can load them automatically.
</details>

### Step 5 — Connect Snowflake to GitHub
Run `snowflake/04_git_integration.sql` (needs ACCOUNTADMIN). It lets Snowflake read the repos under `https://github.com/Dhanyakandasamy`. Your repo is public, so no token is needed.

### Step 6 — Open the dbt project in a Workspace
1. In Snowsight, go to **Projects ► Workspaces**. Open the workspace dropdown (top left), and under **Create Workspace**, choose **From Git repository**.
2. Repository URL: `https://github.com/Dhanyakandasamy/snowflake-dbt-medallion`
3. API integration: `GITHUB_API_INTEGRATION` ► choose **Public repository** ► **Create**.
4. Open the `medallion_dbt` folder. Snowflake recognises it as a dbt project because it contains `dbt_project.yml` and `profiles.yml`.

> A Workspace connected to a **public** repo can't push changes back to GitHub. Edit files on GitHub (or in VS Code and push), then click **Pull** in the Workspace.

### Step 7 — Build Silver and Gold (the Transform)
At the top of the editor, set **Project = medallion_dbt** and **Target = dev**, then run these one at a time:

| Command | What it does | Power BI analogy |
|---|---|---|
| **Compile** | Turns `ref()` / `source()` into plain SQL. Open a model ► *View compiled SQL*. | Looking at the M code behind your steps |
| **Run** | Builds the 8 models in `DEV_SILVER` and `DEV_GOLD` | Refresh |
| **Test** | Runs all 34 tests | Data validation |
| **Build** | `run` + `test` together, in dependency order. Use this day to day. | Refresh with checks |

Open the **DAG** tab to see the lineage:
`bronze sources ► silver_* ► fct_sales ► dim_customers`

There's no `packages.yml`, so you don't need to run **Deps**.

### Step 8 — Compare the layers
```sql
USE ROLE MEDALLION_ROLE; USE WAREHOUSE MEDALLION_WH; USE DATABASE MEDALLION_DB;

-- Bronze vs Silver: the same customers, before and after cleaning
SELECT customer_id, first_name, last_name, email, country, signup_date
FROM BRONZE.CUSTOMERS WHERE customer_id IN ('6','8','9','10');
SELECT customer_id, first_name, last_name, email, country, signup_date
FROM DEV_SILVER.SILVER_CUSTOMERS WHERE customer_id IN (6,8,9,10);

SELECT COUNT(*) FROM DEV_SILVER.SILVER_CUSTOMERS;               -- 50  (duplicate removed)
SELECT DISTINCT order_status FROM DEV_SILVER.SILVER_ORDERS;     -- 4 clean values
SELECT COUNT(*) FROM DEV_GOLD.FCT_SALES;                        -- 514 (the quantity-0 line is gone)

-- Gold: questions a business user would ask
SELECT customer_segment, COUNT(*) AS customers, SUM(lifetime_revenue) AS revenue
FROM DEV_GOLD.DIM_CUSTOMERS GROUP BY 1 ORDER BY revenue DESC;

SELECT d.year_month, p.category, SUM(f.net_revenue) AS revenue
FROM DEV_GOLD.FCT_SALES f
JOIN DEV_GOLD.DIM_DATE d     ON f.order_date = d.date_day
JOIN DEV_GOLD.DIM_PRODUCTS p ON f.product_id = p.product_id
GROUP BY 1, 2 ORDER BY 1, 3 DESC;

SELECT order_id, order_status FROM DEV_SILVER.SILVER_ORDERS WHERE order_id = 1015;  -- pending
```

### Step 9 — Day 2: an incremental load
1. Upload the 2 files from `data/day2/` to `RAW_STAGE`.
2. Run `snowflake/05_load_day2.sql`. Only the 2 new files are loaded, so bronze orders go up to **241**. Bronze now holds **both** versions of order 1015.
3. In the Workspace, run **Build** again (dev).
4. Check the results:
   ```sql
   SELECT COUNT(*) FROM DEV_SILVER.SILVER_ORDERS;    -- 240 (241 bronze rows, 1015 kept once)
   SELECT order_id, order_status, updated_at
   FROM DEV_SILVER.SILVER_ORDERS WHERE order_id = 1015;  -- now 'shipped'
   SELECT COUNT(*) FROM DEV_GOLD.FCT_SALES;          -- 615
   ```
   `silver_orders` only processed the 41 rows loaded since its last run, then **merged** them in: 40 inserts and 1 update. That's the same idea as incremental refresh in Power BI.

### Step 10 — Deploy and schedule (production)
1. In the Workspace, top right, choose **Connect ► Deploy dbt project**. Pick database `MEDALLION_DB` and schema `ORCHESTRATION`, name the object `MEDALLION_DBT_PROJECT`, and click **Deploy**. Make sure the Workspace's role is `MEDALLION_ROLE`.
2. Run `snowflake/06_schedule_pipeline.sql`. It creates a two-step task chain:
   `TASK_LOAD_BRONZE` (daily, 6:00 AM IST) ► `TASK_DBT_BUILD` (`dbt build --target prod`).
   It also runs the chain once right away, so you can watch `SILVER` and `GOLD` get built.
3. Whenever you change a model later: edit it on GitHub ► click **Pull** in the Workspace ► **Redeploy** the dbt project.

> On a trial account, **suspend the tasks** when you're done practising. The commands are at the bottom of `06`.

### Step 11 — Connect Power BI (optional)
In Power BI Desktop, choose **Get Data ► Snowflake**, with warehouse `MEDALLION_WH` and role `MEDALLION_ROLE`. Load `MEDALLION_DB.GOLD.FCT_SALES`, `DIM_CUSTOMERS`, `DIM_PRODUCTS` and `DIM_DATE`. Create relationships on `customer_id`, `product_id` and `order_date → date_day`, then mark `DIM_DATE` as the date table.
Your measures can stay simple, like `Revenue = SUM(FCT_SALES[NET_REVENUE])`, because the heavy work already happened in Silver and Gold.

### Step 12 — Connect Snowflake to Claude (optional)
1. Run `snowflake/07_connect_claude.sql` and copy the **client ID** and **client secret** from the last result.
2. In Claude, go to **Settings ► Connectors ► Add custom connector**. Paste the server URL from the bottom of the script. Then open **Advanced settings** and paste the client ID and secret.
3. Click **Connect** and approve the Snowflake sign-in.
4. In a new chat, turn the connector on from the **+** menu and ask: *"How many rows are in MEDALLION_DB.GOLD.FCT_SALES?"*

Claude gets **read-only** access, using `MEDALLION_ROLE`.

### Clean up
`snowflake/99_cleanup.sql` removes everything.

---

## Expected numbers (to check your work)

| | After day 1 | After day 2 |
|---|---|---|
| BRONZE.CUSTOMERS / ORDERS / ORDER_ITEMS | 51 / 200 / 515 | 51 / 241 / 616 |
| SILVER_CUSTOMERS / SILVER_ORDERS | 50 / 200 | 50 / 240 |
| FCT_SALES rows | 514 | 615 |
| Total `net_revenue` | 1,753,960 | 2,061,441 |
| Order 1015 status | pending | shipped |

## Troubleshooting

| Problem | Fix |
|---|---|
| `Object does not exist or not authorized` | Run `USE ROLE MEDALLION_ROLE;`, and check that you ran `01_setup.sql` as ACCOUNTADMIN first. |
| `COPY` loaded 0 rows the first time | The files aren't in the stage. Run `LIST @MEDALLION_DB.BRONZE.RAW_STAGE;` |
| The Workspace can't see the repo | The URL must start with `https://github.com/Dhanyakandasamy`, and the repo must be public. |
| Warnings about test `arguments` | Harmless. Newer dbt prefers a different YAML style for tests, and this project uses the older one so it works on every dbt version. |
| A test fails | That's tests doing their job. Click the failed test, copy its compiled SQL, and run it to see the bad rows. |
| You want to rebuild `silver_orders` from scratch | Add the flag `--full-refresh` to Build. |
| Task state is `FAILED` | Look at `error_message` in the task history query in `06`. The usual cause is the dbt project not being deployed yet, or being deployed under a different name. |

## Ideas for the next sprint
- Swap the internal stage for an **S3 external stage + Snowpipe** (AWS skills).
- Add a dbt **snapshot** on customers to keep their history (Type 2 SCD).
- Add **source freshness** checks on `_loaded_at`.
- Add `dbt_utils` through `packages.yml`. This needs an external access integration for **Deps**.
- Set up a **CI check** with GitHub Actions + Snowflake CLI that runs `dbt build` on every pull request.
