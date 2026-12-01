# IPL Data Analytics: Match Outcomes and Player Performance

SQL and Power BI analysis of 17 IPL seasons (2008-2024) to find what drives winning: toss decisions, batting first vs chasing, powerplay scoring, and player performance.

## Dataset
[IPL Complete Dataset (2008-2024)](https://www.kaggle.com/datasets/patrickb1912/ipl-complete-dataset-20082020) by Prateek Bhardwaj (Kaggle).
- `matches`: 1,095 matches
- `deliveries`: 260,920 ball-by-ball records

The raw CSV files are not included. Download them from Kaggle and import them into SQLite.

## Tools
SQLite (DB Browser for SQLite) for cleaning and analysis, Power BI for the dashboard.

## Data Cleaning
- Converted text "NA" values to NULL
- Standardized renamed teams (Delhi Daredevils to Delhi Capitals, Kings XI Punjab to Punjab Kings, Royal Challengers Bangalore to Bengaluru)
- Merged 58 venue spellings into 36 stadiums
- Added helper columns: match phase, legal-ball flag, balls-faced flag, super-over flag
- Found 6 rain-affected (D/L) matches whose result label disagreed with the actual batting order, so batting order was taken from ball-by-ball data

## Key Findings
- Chasing teams won **54.28%** of 1,076 decided matches (bat first: 45.72%). Excluding D/L matches, chasing teams won 53.93%, so the result holds.
- Chasing teams won more often in 12 of 17 seasons. Bat first won more in 2010, 2015 and 2023, and 2013 and 2022 were split 50/50.
- Toss winners won **50.83%** of decided matches, close to a coin flip.
- Chennai Super Kings have a 58.23% win rate over 237 decided matches. Mumbai Indians and Chennai Super Kings have 5 titles each.
- Death overs score **9.96** runs per over, against 7.85 in the powerplay and 7.79 in the middle overs. A wicket falls every 11.8 balls in the death overs, against 25.1 in the powerplay.
- Powerplay score matters: teams scoring 60+ won 67.97% batting first and 72.83% chasing, against 34.67% and 43.36% when scoring under 40.
- V Kohli leads all-time runs (8,004) and has the best single season (973 in 2016).
- YS Chahal leads all-time wickets (205).
- Among bowlers with 300+ balls in a phase, average economy is 7.62 in the powerplay, 7.57 in the middle overs and 9.66 in the death overs.

## Dashboard (Power BI)
The file `YOUR_PBIX_FILE_NAME.pbix` is in the repository root.

![Team Overview](screenshots/team_overview.png)
![Season Heatmap](screenshots/season_heatmap.png)
![Powerplay](screenshots/powerplay.png)
![Batting](screenshots/batting.png)
![Season Leaders](screenshots/season_leaders.png)
![Bowling](screenshots/bowling.png)

## SQL Skills Used
Joins, CTEs, subqueries, CASE WHEN, window functions (RANK, LAG, moving average), views.

## Repository Structure
- `sql/01_cleaning.sql`: data cleaning
- `sql/02_batch1_queries.sql`: team, toss and bat first vs chase queries
- `sql/03_views.sql`: the 19 views that feed Power BI
- `screenshots/`: dashboard screenshots

## Limitations
- Bowler phase analysis includes only bowlers with at least 300 legal balls in that phase.
- The "top wicket taker each season" table shows one bowler per season, so ties are not shown.
- D/L matches are included in the headline results, and the check above shows excluding them changes chase win % by only 0.35 points.
- Results describe 2008-2024 overall. Rules and team strengths changed over the years.

## Status
Cleaning, SQL analysis and six Power BI pages are complete. The venue analysis and the Toss and Venue dashboard page are in progress.

## Author
Palakh Vyas
