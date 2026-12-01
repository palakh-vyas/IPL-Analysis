-- IPL analysis views (SQLite)--

CREATE VIEW vw_team_overall AS
WITH tm AS (
    SELECT team1 AS team, winner FROM matches
    UNION ALL
    SELECT team2, winner FROM matches
)
SELECT
    team,
    COUNT(*)                                              AS matches_listed,
    SUM(CASE WHEN winner IS NOT NULL THEN 1 ELSE 0 END)   AS matches_decided,
    SUM(CASE WHEN winner = team THEN 1 ELSE 0 END)        AS wins,
    ROUND(100.0 * SUM(CASE WHEN winner = team THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN winner IS NOT NULL THEN 1 ELSE 0 END), 0), 2) AS win_pct
FROM tm
GROUP BY team;

CREATE VIEW vw_team_season AS
WITH tm AS (
    SELECT season_year, team1 AS team, winner FROM matches
    UNION ALL
    SELECT season_year, team2, winner FROM matches
),
s AS (
    SELECT season_year, team,
           SUM(CASE WHEN winner IS NOT NULL THEN 1 ELSE 0 END) AS matches_decided,
           SUM(CASE WHEN winner = team THEN 1 ELSE 0 END)      AS wins
    FROM tm
    GROUP BY season_year, team
),
champ AS (
    SELECT season_year, winner AS champion FROM matches WHERE match_type = 'Final'
)
SELECT
    s.season_year, s.team, s.matches_decided, s.wins,
    ROUND(100.0 * s.wins / NULLIF(s.matches_decided, 0), 2) AS win_pct,
    RANK() OVER (PARTITION BY s.season_year
                 ORDER BY 1.0 * s.wins / NULLIF(s.matches_decided, 0) DESC) AS season_rank,
    CASE WHEN s.team = c.champion THEN 1 ELSE 0 END AS is_champion
FROM s
LEFT JOIN champ c ON c.season_year = s.season_year;

CREATE VIEW vw_team_bat_chase AS
WITH io AS (
    SELECT winner, team1, team2,
        CASE WHEN toss_decision = 'bat' THEN toss_winner
             WHEN toss_winner = team1 THEN team2
             ELSE team1 END AS bat_first_team
    FROM matches
    WHERE winner IS NOT NULL AND result IN ('runs', 'wickets')
),
rows_ AS (
    SELECT bat_first_team AS team, 'Bat first' AS role,
           CASE WHEN winner = bat_first_team THEN 1 ELSE 0 END AS won
    FROM io
    UNION ALL
    SELECT CASE WHEN bat_first_team = team1 THEN team2 ELSE team1 END, 'Chase',
           CASE WHEN winner <> bat_first_team THEN 1 ELSE 0 END
    FROM io
)
SELECT team, role,
       COUNT(*) AS matches,
       SUM(won) AS wins,
       ROUND(100.0 * SUM(won) / COUNT(*), 2) AS win_pct
FROM rows_
GROUP BY team, role;

CREATE VIEW vw_powerplay_impact AS
WITH pp AS (
    SELECT match_id, inning, batting_team,
           SUM(total_runs) AS pp_runs, SUM(is_wicket) AS pp_wickets
    FROM deliveries
    WHERE phase = 'Powerplay' AND inning IN (1, 2)
    GROUP BY match_id, inning, batting_team
),
j AS (
    SELECT p.inning, p.pp_runs, p.pp_wickets,
           CASE WHEN p.batting_team = m.winner THEN 1 ELSE 0 END AS won
    FROM pp p JOIN matches m ON m.id = p.match_id
    WHERE m.winner IS NOT NULL AND m.method IS NULL AND m.result IN ('runs', 'wickets')
)
SELECT 'Runs' AS measure, inning,
       CASE WHEN pp_runs < 40 THEN '1. Under 40' WHEN pp_runs < 50 THEN '2. 40-49'
            WHEN pp_runs < 60 THEN '3. 50-59' ELSE '4. 60+' END AS band,
       COUNT(*) AS team_innings, SUM(won) AS wins,
       ROUND(100.0 * SUM(won) / COUNT(*), 2) AS win_pct
FROM j GROUP BY inning, band
UNION ALL
SELECT 'Wickets lost', inning,
       CASE WHEN pp_wickets >= 3 THEN '3+' ELSE CAST(pp_wickets AS TEXT) END,
       COUNT(*), SUM(won), ROUND(100.0 * SUM(won) / COUNT(*), 2)
FROM j GROUP BY inning, 3;

CREATE VIEW vw_champions AS
SELECT season_year, winner AS champion
FROM matches WHERE match_type = 'Final';

CREATE VIEW vw_batter_alltime AS
WITH bat AS (
    SELECT batter,
           COUNT(DISTINCT match_id) AS matches,
           SUM(batsman_runs)        AS runs,
           SUM(is_ball_faced)       AS balls,
           SUM(CASE WHEN batsman_runs = 4 THEN 1 ELSE 0 END) AS fours,
           SUM(CASE WHEN batsman_runs = 6 THEN 1 ELSE 0 END) AS sixes,
           SUM(CASE WHEN batsman_runs = 0 AND is_ball_faced = 1 THEN 1 ELSE 0 END) AS dot_balls
    FROM deliveries
    WHERE is_super_over = 0
    GROUP BY batter
),
outs AS (
    SELECT player_dismissed AS batter, COUNT(*) AS dismissals
    FROM deliveries
    WHERE is_super_over = 0 AND is_wicket = 1 AND player_dismissed IS NOT NULL
      AND dismissal_kind <> 'retired hurt'
    GROUP BY player_dismissed
)
SELECT b.batter, b.matches, b.runs, b.balls,
       ROUND(100.0 * b.runs / b.balls, 2)                 AS strike_rate,
       ROUND(1.0 * b.runs / NULLIF(o.dismissals, 0), 2)   AS batting_avg,
       b.fours, b.sixes,
       ROUND(100.0 * (b.fours + b.sixes) / b.balls, 2)    AS boundary_ball_pct,
       ROUND(100.0 * (4*b.fours + 6*b.sixes) / b.runs, 1) AS boundary_run_pct,
       ROUND(100.0 * b.dot_balls / b.balls, 2)            AS dot_ball_pct
FROM bat b
LEFT JOIN outs o ON o.batter = b.batter
WHERE b.runs >= 500;

CREATE VIEW vw_batter_season AS
WITH sb AS (
    SELECT m.season_year, d.batter,
           SUM(d.batsman_runs) AS runs, SUM(d.is_ball_faced) AS balls
    FROM deliveries d JOIN matches m ON m.id = d.match_id
    WHERE d.is_super_over = 0
    GROUP BY m.season_year, d.batter
    HAVING SUM(d.batsman_runs) >= 150
),
r AS (
    SELECT season_year, batter, runs, balls,
           ROUND(100.0 * runs / balls, 2) AS strike_rate,
           ROW_NUMBER() OVER (PARTITION BY season_year ORDER BY runs DESC) AS season_position
    FROM sb
)
SELECT * FROM r WHERE season_position <= 10;

CREATE VIEW vw_batter_phase AS
SELECT phase, batter,
       SUM(batsman_runs)  AS runs,
       SUM(is_ball_faced) AS balls,
       ROUND(100.0 * SUM(batsman_runs) / SUM(is_ball_faced), 2) AS strike_rate,
       ROUND(100.0 * SUM(CASE WHEN batsman_runs IN (4,6) THEN 1 ELSE 0 END) / SUM(is_ball_faced), 2) AS boundary_ball_pct,
       CASE phase WHEN 'Powerplay' THEN 1 WHEN 'Middle' THEN 2 ELSE 3 END AS phase_order
FROM deliveries
WHERE is_super_over = 0
GROUP BY phase, batter
HAVING SUM(is_ball_faced) >= 300;

CREATE VIEW vw_phase_summary AS
SELECT phase,
       SUM(is_legal_ball) AS legal_balls,
       ROUND(6.0 * SUM(total_runs) / SUM(is_legal_ball), 2) AS run_rate,
       SUM(is_wicket) AS wickets,
       ROUND(1.0 * SUM(is_legal_ball) / NULLIF(SUM(is_wicket), 0), 1) AS balls_per_wicket,
       ROUND(100.0 * SUM(CASE WHEN batsman_runs IN (4,6) THEN 1 ELSE 0 END) / SUM(is_ball_faced), 2) AS boundary_pct,
       CASE phase WHEN 'Powerplay' THEN 1 WHEN 'Middle' THEN 2 ELSE 3 END AS phase_order
FROM deliveries
WHERE is_super_over = 0
GROUP BY phase;

CREATE VIEW vw_career_runs AS
WITH sr AS (
    SELECT m.season_year, d.batter, SUM(d.batsman_runs) AS runs
    FROM deliveries d JOIN matches m ON m.id = d.match_id
    WHERE d.is_super_over = 0
      AND d.batter IN ('V Kohli','S Dhawan','RG Sharma','DA Warner','SK Raina')
    GROUP BY m.season_year, d.batter
)
SELECT batter, season_year, runs AS season_runs,
       SUM(runs) OVER (PARTITION BY batter ORDER BY season_year
                       ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS career_runs_so_far
FROM sr;

CREATE VIEW vw_player_of_match AS
SELECT player_of_match, COUNT(*) AS awards
FROM matches
WHERE player_of_match IS NOT NULL
GROUP BY player_of_match;

CREATE VIEW vw_bowler_alltime AS
SELECT bowler,
       COUNT(DISTINCT match_id) AS matches,
       SUM(is_legal_ball)       AS legal_balls,
       SUM(batsman_runs + CASE WHEN extras_type IN ('wides','noballs') THEN extra_runs ELSE 0 END) AS runs_conceded,
       SUM(CASE WHEN is_wicket = 1 AND dismissal_kind IN ('caught','bowled','lbw','caught and bowled','stumped','hit wicket') THEN 1 ELSE 0 END) AS wickets,
       ROUND(6.0 * SUM(batsman_runs + CASE WHEN extras_type IN ('wides','noballs') THEN extra_runs ELSE 0 END) / SUM(is_legal_ball), 2) AS economy,
       ROUND(1.0 * SUM(batsman_runs + CASE WHEN extras_type IN ('wides','noballs') THEN extra_runs ELSE 0 END)
             / NULLIF(SUM(CASE WHEN is_wicket = 1 AND dismissal_kind IN ('caught','bowled','lbw','caught and bowled','stumped','hit wicket') THEN 1 ELSE 0 END), 0), 2) AS bowling_avg,
       ROUND(1.0 * SUM(is_legal_ball)
             / NULLIF(SUM(CASE WHEN is_wicket = 1 AND dismissal_kind IN ('caught','bowled','lbw','caught and bowled','stumped','hit wicket') THEN 1 ELSE 0 END), 0), 1) AS balls_per_wicket
FROM deliveries
WHERE is_super_over = 0
GROUP BY bowler
HAVING SUM(is_legal_ball) >= 300;

CREATE VIEW vw_bowler_season AS
WITH sb AS (
    SELECT m.season_year, d.bowler,
           SUM(CASE WHEN d.is_wicket = 1 AND d.dismissal_kind IN ('caught','bowled','lbw','caught and bowled','stumped','hit wicket') THEN 1 ELSE 0 END) AS wickets,
           SUM(d.is_legal_ball) AS legal_balls,
           SUM(d.batsman_runs + CASE WHEN d.extras_type IN ('wides','noballs') THEN d.extra_runs ELSE 0 END) AS runs_conceded
    FROM deliveries d JOIN matches m ON m.id = d.match_id
    WHERE d.is_super_over = 0
    GROUP BY m.season_year, d.bowler
    HAVING SUM(d.is_legal_ball) >= 60
),
r AS (
    SELECT season_year, bowler, wickets, legal_balls,
           ROUND(6.0 * runs_conceded / legal_balls, 2) AS economy,
           ROW_NUMBER() OVER (PARTITION BY season_year
                              ORDER BY wickets DESC, 1.0 * runs_conceded / legal_balls ASC) AS season_position
    FROM sb
)
SELECT * FROM r WHERE season_position <= 10;

CREATE VIEW vw_bowler_phase AS
SELECT phase, bowler,
       SUM(is_legal_ball) AS legal_balls,
       SUM(CASE WHEN is_wicket = 1 AND dismissal_kind IN ('caught','bowled','lbw','caught and bowled','stumped','hit wicket') THEN 1 ELSE 0 END) AS wickets,
       ROUND(6.0 * SUM(batsman_runs + CASE WHEN extras_type IN ('wides','noballs') THEN extra_runs ELSE 0 END) / SUM(is_legal_ball), 2) AS economy,
       CASE phase WHEN 'Powerplay' THEN 1 WHEN 'Middle' THEN 2 ELSE 3 END AS phase_order
FROM deliveries
WHERE is_super_over = 0
GROUP BY phase, bowler
HAVING SUM(is_legal_ball) >= 300;

CREATE VIEW vw_toss_season AS
SELECT season_year,
       COUNT(*) AS matches,
       ROUND(100.0 * SUM(CASE WHEN toss_winner = winner THEN 1 ELSE 0 END) / COUNT(*), 2) AS toss_winner_win_pct,
       ROUND(100.0 * SUM(CASE WHEN toss_decision = 'field' THEN 1 ELSE 0 END) / COUNT(*), 2) AS chose_field_pct
FROM matches
WHERE winner IS NOT NULL AND toss_winner IS NOT NULL
GROUP BY season_year;

CREATE VIEW vw_venue_toss AS
SELECT venue,
       COUNT(*) AS matches,
       ROUND(100.0 * SUM(CASE WHEN toss_winner = winner THEN 1 ELSE 0 END) / COUNT(*), 2) AS toss_win_pct,
       ROUND(100.0 * SUM(CASE WHEN toss_decision = 'field' THEN 1 ELSE 0 END) / COUNT(*), 2) AS chose_field_pct
FROM matches
WHERE winner IS NOT NULL AND toss_winner IS NOT NULL
GROUP BY venue
HAVING COUNT(*) >= 20;

CREATE VIEW vw_venue_scoring AS
WITH fi AS (
    SELECT match_id, SUM(total_runs) AS score
    FROM deliveries WHERE inning = 1 GROUP BY match_id
),
league AS (
    SELECT AVG(f.score) AS league_avg
    FROM fi f JOIN matches m ON m.id = f.match_id WHERE m.method IS NULL
),
sc AS (
    SELECT m.venue, COUNT(*) AS matches, AVG(f.score) AS avg_score,
           MIN(f.score) AS lowest, MAX(f.score) AS highest
    FROM fi f JOIN matches m ON m.id = f.match_id
    WHERE m.method IS NULL
    GROUP BY m.venue HAVING COUNT(*) >= 20
),
bf AS (
    SELECT m.venue, COUNT(*) AS decided_matches,
           ROUND(100.0 * SUM(CASE WHEN m.winner =
               CASE WHEN m.toss_decision = 'bat' THEN m.toss_winner
                    WHEN m.toss_winner = m.team1 THEN m.team2 ELSE m.team1 END
               THEN 1 ELSE 0 END) / COUNT(*), 2) AS bat_first_win_pct
    FROM matches m
    WHERE m.winner IS NOT NULL AND m.result IN ('runs','wickets') AND m.method IS NULL
    GROUP BY m.venue
)
SELECT sc.venue, sc.matches,
       ROUND(sc.avg_score, 1) AS avg_first_inns,
       ROUND(sc.avg_score - l.league_avg, 1) AS diff_vs_league,
       sc.lowest, sc.highest,
       bf.decided_matches, bf.bat_first_win_pct
FROM sc
CROSS JOIN league l
LEFT JOIN bf ON bf.venue = sc.venue;

CREATE VIEW vw_season_chase AS
WITH io AS (
    SELECT season_year, winner,
        CASE WHEN toss_decision = 'bat' THEN toss_winner
             WHEN toss_winner = team1 THEN team2 ELSE team1 END AS bat_first_team
    FROM matches
    WHERE winner IS NOT NULL AND result IN ('runs', 'wickets')
),
s AS (
    SELECT season_year, COUNT(*) AS decided_matches,
           ROUND(100.0 * SUM(CASE WHEN winner = bat_first_team THEN 1 ELSE 0 END) / COUNT(*), 2) AS bat_first_win_pct,
           ROUND(100.0 * SUM(CASE WHEN winner <> bat_first_team THEN 1 ELSE 0 END) / COUNT(*), 2) AS chase_win_pct
    FROM io GROUP BY season_year
)
SELECT *, ROUND(AVG(chase_win_pct) OVER (ORDER BY season_year ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS chase_win_pct_3yr_avg
FROM s;

CREATE VIEW vw_season_scoring AS
WITH fi AS (
    SELECT match_id, SUM(total_runs) AS score
    FROM deliveries WHERE inning = 1 GROUP BY match_id
),
s AS (
    SELECT m.season_year, COUNT(*) AS matches, AVG(f.score) AS avg_score
    FROM fi f JOIN matches m ON m.id = f.match_id
    WHERE m.method IS NULL
    GROUP BY m.season_year
)
SELECT season_year, matches,
       ROUND(avg_score, 1) AS avg_first_inns,
       ROUND(avg_score - LAG(avg_score) OVER (ORDER BY season_year), 1) AS change_vs_prev_season
FROM s;
