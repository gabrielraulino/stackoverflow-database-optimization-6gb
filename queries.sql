-- Q1
---
explain analyze
SELECT
    date_trunc('month', p.creationdate) AS mes,
    COUNT(*) AS qtd_perguntas
FROM posts p
WHERE p.posttypeid = 1
  AND p.creationdate >= CAST(:data_inicio AS timestamp)
  AND p.creationdate < CAST(:data_fim AS timestamp)
  AND  p.tags ILIKE '%<' || :tag  || '>%'
GROUP BY 1
ORDER BY 1;

--- before indexes
-- Finalize GroupAggregate  (cost=378392.07..378620.10 rows=1882 width=16) (actual time=451.557..453.173 rows=2 loops=1)
-- "  Group Key: (date_trunc('month'::text, creationdate))"
--   ->  Gather Merge  (cost=378392.07..378588.74 rows=1568 width=16) (actual time=447.420..453.113 rows=6 loops=1)
--         Workers Planned: 2
--         Workers Launched: 2
--         ->  Partial GroupAggregate  (cost=377392.05..377407.73 rows=784 width=16) (actual time=362.900..367.321 rows=2 loops=3)
-- "              Group Key: (date_trunc('month'::text, creationdate))"
--               ->  Sort  (cost=377392.05..377394.01 rows=784 width=8) (actual time=358.435..362.837 rows=3013 loops=3)
-- "                    Sort Key: (date_trunc('month'::text, creationdate))"
--                     Sort Method: quicksort  Memory: 97kB
--                     Worker 0:  Sort Method: quicksort  Memory: 97kB
--                     Worker 1:  Sort Method: quicksort  Memory: 97kB
--                     ->  Parallel Seq Scan on posts p  (cost=0.00..377354.36 rows=784 width=8) (actual time=127.223..354.076 rows=3013 loops=3)
--                           Filter: ((creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone) AND ((tags)::text ~~* '%<java>%'::text) AND (posttypeid = 1))
--                           Rows Removed by Filter: 1223883
-- Planning Time: 0.255 ms
-- JIT:
--   Functions: 27
-- "  Options: Inlining false, Optimization false, Expressions true, Deforming true"
-- "  Timing: Generation 2.513 ms (Deform 1.044 ms), Inlining 0.000 ms, Optimization 1.229 ms, Emission 20.645 ms, Total 24.388 ms"
-- Execution Time: 454.217 ms



--- after indexes
-- GroupAggregate  (cost=10711.82..10749.46 rows=1882 width=16) (actual time=145.995..158.263 rows=2 loops=1)
-- "  Group Key: (date_trunc('month'::text, creationdate))"
--   ->  Sort  (cost=10711.82..10716.53 rows=1882 width=8) (actual time=133.834..145.892 rows=9039 loops=1)
-- "        Sort Key: (date_trunc('month'::text, creationdate))"
--         Sort Method: quicksort  Memory: 385kB
--         ->  Bitmap Heap Scan on posts p  (cost=3473.45..10609.46 rows=1882 width=8) (actual time=41.416..120.985 rows=9039 loops=1)
--               Recheck Cond: (((tags)::text ~~* '%<java>%'::text) AND (posttypeid = 1) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--               Rows Removed by Index Recheck: 40535
--               Heap Blocks: exact=3980 lossy=4302
--               ->  BitmapAnd  (cost=3473.45..3473.45 rows=1882 width=0) (actual time=40.398..40.406 rows=0 loops=1)
--                     ->  Bitmap Index Scan on idx_posts_q5_tags_trgm  (cost=0.00..487.81 rows=64814 width=0) (actual time=26.475..26.477 rows=83909 loops=1)
--                           Index Cond: ((tags)::text ~~* '%<java>%'::text)
--                     ->  Bitmap Index Scan on idx_posts_q5_question_creationdate  (cost=0.00..2984.45 rows=106882 width=0) (actual time=9.725..9.727 rows=122319 loops=1)
--                           Index Cond: ((posttypeid = 1) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
-- Planning Time: 38.122 ms
-- Execution Time: 158.329 ms


-- Q2
---
explain analyze
WITH posts_agg AS (
    SELECT
        owneruserid AS userid,
        COUNT(*) AS qtd_posts
    FROM posts
    WHERE owneruserid IS NOT NULL
      AND creationdate >= CAST(:data_inicio AS timestamp)
      AND creationdate < CAST(:data_fim AS timestamp)

    GROUP BY owneruserid
),
     comments_agg AS (
         SELECT
             userid,
             COUNT(*) AS qtd_comments
         FROM comments
         WHERE userid IS NOT NULL
           AND creationdate >= CAST(:data_inicio AS timestamp)

           AND creationdate < CAST(:data_fim AS timestamp)

         GROUP BY userid
     )
SELECT
    u.displayname,
    COALESCE(p.qtd_posts, 0)    AS qtd_posts,
    COALESCE(c.qtd_comments, 0) AS qtd_comments,
    COALESCE(p.qtd_posts, 0) + COALESCE(c.qtd_comments, 0) AS total_atividade
FROM users u
         LEFT JOIN posts_agg p ON p.userid = u.id
         LEFT JOIN comments_agg c ON c.userid = u.id
WHERE COALESCE(p.qtd_posts, 0) + COALESCE(c.qtd_comments, 0) > 0
ORDER BY total_atividade DESC
LIMIT 20;

-- before indexes
-- Limit  (cost=526729.64..526729.69 rows=20 width=33) (actual time=5159.824..5160.141 rows=20 loops=1)
--   ->  Sort  (cost=526729.64..526978.48 rows=99537 width=33) (actual time=4901.927..4902.181 rows=20 loops=1)
-- "        Sort Key: ((COALESCE(p.qtd_posts, '0'::bigint) + COALESCE(c.qtd_comments, '0'::bigint))) DESC"
--         Sort Method: top-N heapsort  Memory: 27kB
--         ->  Hash Left Join  (cost=513830.31..524081.00 rows=99537 width=33) (actual time=2934.559..4797.806 rows=70088 loops=1)
--               Hash Cond: (u.id = c.userid)
-- "              Filter: ((COALESCE(p.qtd_posts, '0'::bigint) + COALESCE(c.qtd_comments, '0'::bigint)) > 0)"
--               Rows Removed by Filter: 228523
--               ->  Hash Left Join  (cost=383026.07..392244.04 rows=298611 width=21) (actual time=1780.072..3078.695 rows=298611 loops=1)
--                     Hash Cond: (u.id = p.userid)
--                     ->  Seq Scan on users u  (cost=0.00..8434.11 rows=298611 width=13) (actual time=0.045..423.978 rows=298611 loops=1)
--                     ->  Hash  (cost=382623.72..382623.72 rows=32188 width=12) (actual time=1779.960..1780.103 rows=67581 loops=1)
--                           Buckets: 131072 (originally 32768)  Batches: 1 (originally 1)  Memory Usage: 3928kB
--                           ->  Subquery Scan on p  (cost=374147.02..382623.72 rows=32188 width=12) (actual time=958.825..1674.233 rows=67581 loops=1)
--                                 ->  Finalize GroupAggregate  (cost=374147.02..382301.84 rows=32188 width=12) (actual time=958.818..1484.967 rows=67581 loops=1)
--                                       Group Key: posts.owneruserid
--                                       ->  Gather Merge  (cost=374147.02..381658.08 rows=64376 width=12) (actual time=958.766..1227.374 rows=109468 loops=1)
--                                             Workers Planned: 2
--                                             Workers Launched: 2
--                                             ->  Sort  (cost=373147.00..373227.47 rows=32188 width=12) (actual time=940.659..998.759 rows=36489 loops=3)
--                                                   Sort Key: posts.owneruserid
--                                                   Sort Method: quicksort  Memory: 2668kB
--                                                   Worker 0:  Sort Method: quicksort  Memory: 2681kB
--                                                   Worker 1:  Sort Method: quicksort  Memory: 2682kB
--                                                   ->  Partial HashAggregate  (cost=370415.16..370737.04 rows=32188 width=12) (actual time=810.155..873.532 rows=36489 loops=3)
--                                                         Group Key: posts.owneruserid
--                                                         Batches: 1  Memory Usage: 3857kB
--                                                         Worker 0:  Batches: 1  Memory Usage: 3857kB
--                                                         Worker 1:  Batches: 1  Memory Usage: 3857kB
--                                                         ->  Parallel Seq Scan on posts  (cost=0.00..369684.30 rows=146173 width=4) (actual time=92.645..598.477 rows=123554 loops=3)
--                                                               Filter: ((owneruserid IS NOT NULL) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                                               Rows Removed by Filter: 1103342
--               ->  Hash  (cost=130503.32..130503.32 rows=24074 width=12) (actual time=1154.360..1154.431 rows=41724 loops=1)
--                     Buckets: 65536 (originally 32768)  Batches: 1 (originally 1)  Memory Usage: 2305kB
--                     ->  Subquery Scan on c  (cost=130021.84..130503.32 rows=24074 width=12) (actual time=917.887..1092.339 rows=41724 loops=1)
--                           ->  Finalize HashAggregate  (cost=130021.84..130262.58 rows=24074 width=12) (actual time=917.878..979.835 rows=41724 loops=1)
--                                 Group Key: comments.userid
--                                 Batches: 1  Memory Usage: 4369kB
--                                 ->  Gather  (cost=124725.56..129781.10 rows=48148 width=12) (actual time=619.353..796.891 rows=74190 loops=1)
--                                       Workers Planned: 2
--                                       Workers Launched: 2
--                                       ->  Partial HashAggregate  (cost=123725.56..123966.30 rows=24074 width=12) (actual time=603.986..642.380 rows=24730 loops=3)
--                                             Group Key: comments.userid
--                                             Batches: 1  Memory Usage: 2577kB
--                                             Worker 0:  Batches: 1  Memory Usage: 2577kB
--                                             Worker 1:  Batches: 1  Memory Usage: 2577kB
--                                             ->  Parallel Seq Scan on comments  (cost=0.00..122919.33 rows=161245 width=4) (actual time=94.377..390.956 rows=125165 loops=3)
--                                                   Filter: ((userid IS NOT NULL) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                                   Rows Removed by Filter: 992666
-- Planning Time: 0.266 ms
-- JIT:
--   Functions: 69
-- "  Options: Inlining true, Optimization true, Expressions true, Deforming true"
-- "  Timing: Generation 4.207 ms (Deform 1.805 ms), Inlining 237.278 ms, Optimization 316.212 ms, Emission 196.550 ms, Total 754.248 ms"
-- Execution Time: 5162.574 ms



-- after indexes
---
-- Limit  (cost=196397.54..196399.87 rows=20 width=33) (actual time=4452.572..4459.788 rows=20 loops=1)
--   ->  Gather Merge  (cost=196397.54..206075.48 rows=82948 width=33) (actual time=4443.885..4451.048 rows=20 loops=1)
--         Workers Planned: 2
--         Workers Launched: 2
--         ->  Sort  (cost=195397.51..195501.20 rows=41474 width=33) (actual time=4423.552..4423.614 rows=17 loops=3)
-- "              Sort Key: ((COALESCE(p.qtd_posts, '0'::bigint) + COALESCE(c.qtd_comments, '0'::bigint))) DESC"
--               Sort Method: top-N heapsort  Memory: 27kB
--               Worker 0:  Sort Method: top-N heapsort  Memory: 27kB
--               Worker 1:  Sort Method: top-N heapsort  Memory: 27kB
--               ->  Hash Left Join  (cost=186844.80..194293.90 rows=41474 width=33) (actual time=3691.802..4385.347 rows=23363 loops=3)
--                     Hash Cond: (u.id = c.userid)
-- "                    Filter: ((COALESCE(p.qtd_posts, '0'::bigint) + COALESCE(c.qtd_comments, '0'::bigint)) > 0)"
--                     Rows Removed by Filter: 76174
--                     ->  Hash Left Join  (cost=97011.84..104030.66 rows=124421 width=21) (actual time=1906.228..2398.537 rows=99537 loops=3)
--                           Hash Cond: (u.id = p.userid)
--                           ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=0.034..167.580 rows=99537 loops=3)
--                           ->  Hash  (cost=96609.49..96609.49 rows=32188 width=12) (actual time=1906.010..1906.022 rows=67581 loops=3)
--                                 Buckets: 131072 (originally 32768)  Batches: 1 (originally 1)  Memory Usage: 3928kB
--                                 ->  Subquery Scan on p  (cost=0.43..96609.49 rows=32188 width=12) (actual time=10.271..1789.551 rows=67581 loops=3)
--                                       ->  GroupAggregate  (cost=0.43..96287.61 rows=32188 width=12) (actual time=10.263..1575.204 rows=67581 loops=3)
--                                             Group Key: posts.owneruserid
--                                             ->  Index Only Scan using idx_posts_q2_owner_creationdate on posts  (cost=0.43..94211.66 rows=350815 width=4) (actual time=3.220..869.302 rows=370661 loops=3)
--                                                   Index Cond: ((creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                                   Heap Fetches: 0
--                     ->  Hash  (cost=89532.03..89532.03 rows=24074 width=12) (actual time=1785.308..1785.319 rows=41724 loops=3)
--                           Buckets: 65536 (originally 32768)  Batches: 1 (originally 1)  Memory Usage: 2305kB
--                           ->  Subquery Scan on c  (cost=0.43..89532.03 rows=24074 width=12) (actual time=0.181..1713.725 rows=41724 loops=3)
--                                 ->  GroupAggregate  (cost=0.43..89291.29 rows=24074 width=12) (actual time=0.172..1580.550 rows=41724 loops=3)
--                                       Group Key: comments.userid
--                                       ->  Index Only Scan using idx_comments_q2_user_creationdate on comments  (cost=0.43..87115.60 rows=386989 width=4) (actual time=0.113..914.280 rows=375495 loops=3)
--                                             Index Cond: ((creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                             Heap Fetches: 0
-- Planning Time: 0.414 ms
-- JIT:
--   Functions: 82
-- "  Options: Inlining false, Optimization false, Expressions true, Deforming true"
-- "  Timing: Generation 3.661 ms (Deform 0.818 ms), Inlining 0.000 ms, Optimization 1.412 ms, Emission 28.556 ms, Total 33.629 ms"
-- Execution Time: 4461.069 ms



-- Q3
---
explain analyze
SELECT
    u.displayname,
    COUNT(*) AS qtd_respostas,
    SUM(p.score) AS score_total_respostas,
    ROUND(AVG(p.score)::numeric, 2) AS score_medio_por_resposta
FROM posts p
         JOIN users u ON u.id = p.owneruserid
WHERE p.posttypeid = 2
  AND p.owneruserid IS NOT NULL
  AND p.creationdate >= CAST(:data_inicio AS timestamp)
  AND p.creationdate < CAST(:data_fim AS timestamp)
GROUP BY u.displayname
ORDER BY score_total_respostas DESC
LIMIT 20;
-- Q3
-- before indexes
-- Limit  (cost=420143.07..420143.12 rows=20 width=57) (actual time=1947.367..1953.178 rows=20 loops=1)
--   ->  Sort  (cost=420143.07..420370.91 rows=91136 width=57) (actual time=1936.294..1942.046 rows=20 loops=1)
--         Sort Key: (sum(p.score)) DESC
--         Sort Method: top-N heapsort  Memory: 27kB
--         ->  Finalize GroupAggregate  (cost=391329.69..417717.98 rows=91136 width=57) (actual time=1315.408..1888.395 rows=32837 loops=1)
--               Group Key: u.displayname
--               ->  Gather Merge  (cost=391329.69..414528.22 rows=182272 width=57) (actual time=1315.358..1741.506 rows=54567 loops=1)
--                     Workers Planned: 2
--                     Workers Launched: 2
--                     ->  Partial GroupAggregate  (cost=390329.67..392489.48 rows=91136 width=57) (actual time=1293.453..1601.942 rows=18189 loops=3)
--                           Group Key: u.displayname
--                           ->  Sort  (cost=390329.67..390579.36 rows=99876 width=13) (actual time=1293.384..1431.872 rows=83334 loops=3)
--                                 Sort Key: u.displayname
--                                 Sort Method: external merge  Disk: 2136kB
--                                 Worker 0:  Sort Method: external merge  Disk: 2088kB
--                                 Worker 1:  Sort Method: external merge  Disk: 2120kB
--                                 ->  Parallel Hash Join  (cost=8247.48..382036.04 rows=99876 width=13) (actual time=396.948..1074.435 rows=83334 loops=3)
--                                       Hash Cond: (p.owneruserid = u.id)
--                                       ->  Parallel Seq Scan on posts p  (cost=0.00..373518.35 rows=102940 width=8) (actual time=59.508..462.296 rows=83340 loops=3)
--                                             Filter: ((owneruserid IS NOT NULL) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone) AND (posttypeid = 2))
--                                             Rows Removed by Filter: 1143556
--                                       ->  Parallel Hash  (cost=6692.21..6692.21 rows=124421 width=13) (actual time=335.735..335.740 rows=99537 loops=3)
--                                             Buckets: 524288  Batches: 1  Memory Usage: 18496kB
--                                             ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=7.934..167.190 rows=99537 loops=3)
-- Planning Time: 0.258 ms
-- JIT:
--   Functions: 58
-- "  Options: Inlining false, Optimization false, Expressions true, Deforming true"
-- "  Timing: Generation 4.438 ms (Deform 2.277 ms), Inlining 0.000 ms, Optimization 2.566 ms, Emission 32.287 ms, Total 39.291 ms"
-- Execution Time: 1955.200 ms


-- after indexes
-- Limit  (cost=411685.10..411685.15 rows=20 width=57) (actual time=1750.162..1757.753 rows=20 loops=1)
--   ->  Sort  (cost=411685.10..411912.94 rows=91136 width=57) (actual time=1738.512..1746.047 rows=20 loops=1)
--         Sort Key: (sum(p.score)) DESC
--         Sort Method: top-N heapsort  Memory: 27kB
--         ->  Finalize GroupAggregate  (cost=382871.72..409260.00 rows=91136 width=57) (actual time=1104.349..1693.015 rows=32837 loops=1)
--               Group Key: u.displayname
--               ->  Gather Merge  (cost=382871.72..406070.24 rows=182272 width=57) (actual time=1104.288..1543.218 rows=56705 loops=1)
--                     Workers Planned: 2
--                     Workers Launched: 2
--                     ->  Partial GroupAggregate  (cost=381871.69..384031.50 rows=91136 width=57) (actual time=1082.755..1391.577 rows=18902 loops=3)
--                           Group Key: u.displayname
--                           ->  Sort  (cost=381871.69..382121.38 rows=99876 width=13) (actual time=1082.681..1220.807 rows=83334 loops=3)
--                                 Sort Key: u.displayname
--                                 Sort Method: external merge  Disk: 2184kB
--                                 Worker 0:  Sort Method: external merge  Disk: 2120kB
--                                 Worker 1:  Sort Method: external merge  Disk: 2048kB
--                                 ->  Parallel Hash Join  (cost=15416.61..373578.07 rows=99876 width=13) (actual time=390.830..862.223 rows=83334 loops=3)
--                                       Hash Cond: (p.owneruserid = u.id)
--                                       ->  Parallel Bitmap Heap Scan on posts p  (cost=7169.13..365060.37 rows=102940 width=8) (actual time=27.343..229.277 rows=83340 loops=3)
--                                             Recheck Cond: ((posttypeid = 2) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                             Filter: (owneruserid IS NOT NULL)
--                                             Rows Removed by Filter: 981
--                                             Heap Blocks: exact=12528
--                                             ->  Bitmap Index Scan on idx_posts_q5_question_creationdate  (cost=0.00..7107.37 rows=254635 width=0) (actual time=21.689..21.691 rows=252963 loops=1)
--                                                   Index Cond: ((posttypeid = 2) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                       ->  Parallel Hash  (cost=6692.21..6692.21 rows=124421 width=13) (actual time=361.870..361.876 rows=99537 loops=3)
--                                             Buckets: 524288  Batches: 1  Memory Usage: 18496kB
--                                             ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=9.712..181.873 rows=99537 loops=3)
-- Planning Time: 0.398 ms
-- JIT:
--   Functions: 64
-- "  Options: Inlining false, Optimization false, Expressions true, Deforming true"
-- "  Timing: Generation 4.774 ms (Deform 2.254 ms), Inlining 0.000 ms, Optimization 2.319 ms, Emission 38.594 ms, Total 45.688 ms"
-- Execution Time: 1759.886 ms


-- Q4
---
explain analyze
SELECT
    u.displayname,
    COUNT(v.id) AS qtd_upvotes
FROM votes v
         JOIN posts p ON p.id = v.postid
         JOIN users u ON u.id = p.owneruserid
WHERE v.votetypeid = 2 -- upvote
  AND v.creationdate >= CAST(:data_inicio AS timestamp)
  AND v.creationdate < CAST(:data_fim AS timestamp)
GROUP BY u.displayname
ORDER BY qtd_upvotes DESC
LIMIT 10;

-- before indexes
-- Limit  (cost=593386.13..593386.16 rows=10 width=17) (actual time=8935.852..8995.680 rows=10 loops=1)
--   ->  Sort  (cost=593386.13..593613.97 rows=91136 width=17) (actual time=8773.425..8833.225 rows=10 loops=1)
--         Sort Key: (count(v.id)) DESC
--         Sort Method: top-N heapsort  Memory: 25kB
--         ->  Finalize GroupAggregate  (cost=565553.34..591416.72 rows=91136 width=17) (actual time=7510.791..8743.432 rows=55971 loops=1)
--               Group Key: u.displayname
--               ->  Gather Merge  (cost=565553.34..589594.00 rows=182272 width=17) (actual time=7510.721..8500.080 rows=95979 loops=1)
--                     Workers Planned: 2
--                     Workers Launched: 2
--                     ->  Partial GroupAggregate  (cost=564553.32..567555.26 rows=91136 width=17) (actual time=7484.780..8230.677 rows=31993 loops=3)
--                           Group Key: u.displayname
--                           ->  Sort  (cost=564553.32..565250.18 rows=278745 width=13) (actual time=7484.693..7836.537 rows=207606 loops=3)
--                                 Sort Key: u.displayname
--                                 Sort Method: external merge  Disk: 5240kB
--                                 Worker 0:  Sort Method: external merge  Disk: 5224kB
--                                 Worker 1:  Sort Method: external merge  Disk: 5320kB
--                                 ->  Parallel Hash Join  (cost=395424.93..534575.80 rows=278745 width=13) (actual time=5781.220..6940.434 rows=207606 loops=3)
--                                       Hash Cond: (p.owneruserid = u.id)
--                                       ->  Parallel Hash Join  (cost=387177.45..525574.16 rows=287297 width=8) (actual time=5226.927..5706.716 rows=211743 loops=3)
--                                             Hash Cond: (v.postid = p.id)
--                                             ->  Parallel Seq Scan on votes v  (cost=0.00..129405.56 rows=287297 width=8) (actual time=42.309..518.225 rows=240035 loops=3)
--                                                   Filter: ((creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone) AND (votetypeid = 2))
--                                                   Rows Removed by Filter: 2914505
--                                             ->  Parallel Hash  (cost=362016.20..362016.20 rows=1533620 width=8) (actual time=4285.093..4285.098 rows=1226896 loops=3)
--                                                   Buckets: 262144  Batches: 32  Memory Usage: 6592kB
--                                                   ->  Parallel Seq Scan on posts p  (cost=0.00..362016.20 rows=1533620 width=8) (actual time=0.144..2212.468 rows=1226896 loops=3)
--                                       ->  Parallel Hash  (cost=6692.21..6692.21 rows=124421 width=13) (actual time=552.834..552.839 rows=99537 loops=3)
--                                             Buckets: 524288  Batches: 1  Memory Usage: 18496kB
--                                             ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=181.903..362.083 rows=99537 loops=3)
-- Planning Time: 0.386 ms
-- JIT:
--   Functions: 79
-- "  Options: Inlining true, Optimization true, Expressions true, Deforming true"
-- "  Timing: Generation 3.380 ms (Deform 1.460 ms), Inlining 153.810 ms, Optimization 332.038 ms, Emission 222.723 ms, Total 711.951 ms"
-- Execution Time: 8998.790 ms


-- after indexes
-- Limit  (cost=548712.13..548712.15 rows=10 width=17) (actual time=8786.957..8847.937 rows=10 loops=1)
--   ->  Sort  (cost=548712.13..548939.97 rows=91136 width=17) (actual time=8620.104..8681.057 rows=10 loops=1)
--         Sort Key: (count(v.id)) DESC
--         Sort Method: top-N heapsort  Memory: 25kB
--         ->  Finalize GroupAggregate  (cost=520879.33..546742.71 rows=91136 width=17) (actual time=7342.314..8590.191 rows=55971 loops=1)
--               Group Key: u.displayname
--               ->  Gather Merge  (cost=520879.33..544919.99 rows=182272 width=17) (actual time=7342.247..8343.240 rows=95987 loops=1)
--                     Workers Planned: 2
--                     Workers Launched: 2
--                     ->  Partial GroupAggregate  (cost=519879.31..522881.26 rows=91136 width=17) (actual time=7313.974..8060.091 rows=31996 loops=3)
--                           Group Key: u.displayname
--                           ->  Sort  (cost=519879.31..520576.17 rows=278745 width=13) (actual time=7313.887..7666.133 rows=207606 loops=3)
--                                 Sort Key: u.displayname
--                                 Sort Method: external merge  Disk: 5272kB
--                                 Worker 0:  Sort Method: external merge  Disk: 5304kB
--                                 Worker 1:  Sort Method: external merge  Disk: 5208kB
--                                 ->  Parallel Hash Join  (cost=414728.78..489901.80 rows=278745 width=13) (actual time=5602.652..6761.962 rows=207606 loops=3)
--                                       Hash Cond: (p.owneruserid = u.id)
--                                       ->  Parallel Hash Join  (cost=406481.30..480900.15 rows=287297 width=8) (actual time=5122.666..5596.353 rows=211743 loops=3)
--                                             Hash Cond: (v.postid = p.id)
--                                             ->  Parallel Bitmap Heap Scan on votes v  (cost=19303.85..84731.55 rows=287297 width=8) (actual time=26.309..424.754 rows=240035 loops=3)
--                                                   Recheck Cond: ((votetypeid = 2) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                                   Heap Blocks: exact=1886
--                                                   ->  Bitmap Index Scan on idx_votes_q4_type_creationdate_postid  (cost=0.00..19131.47 rows=689513 width=0) (actual time=25.517..25.529 rows=720104 loops=1)
--                                                         Index Cond: ((votetypeid = 2) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                             ->  Parallel Hash  (cost=362016.20..362016.20 rows=1533620 width=8) (actual time=4278.230..4278.235 rows=1226896 loops=3)
--                                                   Buckets: 262144  Batches: 32  Memory Usage: 6592kB
--                                                   ->  Parallel Seq Scan on posts p  (cost=0.00..362016.20 rows=1533620 width=8) (actual time=0.080..2217.367 rows=1226896 loops=3)
--                                       ->  Parallel Hash  (cost=6692.21..6692.21 rows=124421 width=13) (actual time=478.405..478.410 rows=99537 loops=3)
--                                             Buckets: 524288  Batches: 1  Memory Usage: 18496kB
--                                             ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=134.852..302.046 rows=99537 loops=3)
-- Planning Time: 0.445 ms
-- JIT:
--   Functions: 79
-- "  Options: Inlining true, Optimization true, Expressions true, Deforming true"
-- "  Timing: Generation 3.348 ms (Deform 1.454 ms), Inlining 137.415 ms, Optimization 249.693 ms, Emission 184.610 ms, Total 575.065 ms"
-- Execution Time: 8850.772 ms



-- Q5
---
explain analyze
WITH answers AS (
    SELECT parentid AS question_id, COUNT(*) AS qtd_respostas
    FROM posts
    WHERE posttypeid = 2
    GROUP BY parentid
),
     comments_q AS (
         SELECT postid AS question_id, COUNT(*) AS qtd_comentarios
         FROM comments
         GROUP BY postid
     ),
     votes_q AS (
         SELECT
             postid AS question_id,
             SUM(CASE WHEN votetypeid = 2 THEN 1 ELSE 0 END) AS upvotes,
             SUM(CASE WHEN votetypeid = 3 THEN 1 ELSE 0 END) AS downvotes
         FROM votes
         GROUP BY postid
     ),
     favorites AS (
         SELECT postid AS question_id, COUNT(*) AS qtd_favoritos
         FROM votes
         WHERE votetypeid = 5
         GROUP BY postid
     )
SELECT
    q.id,
    q.title,
    q.creationdate,
    COALESCE(a.qtd_respostas, 0) AS qtd_respostas,
    COALESCE(c.qtd_comentarios, 0) AS qtd_comentarios,
    COALESCE(v.upvotes, 0) AS upvotes,
    COALESCE(v.downvotes, 0) AS downvotes,
    (COALESCE(v.upvotes, 0) - COALESCE(v.downvotes, 0)) AS score_votos,
    COALESCE(f.qtd_favoritos, 0) AS favoritos,
    COALESCE(q.viewcount, 0) AS views,
    (
        (COALESCE(a.qtd_respostas, 0) * 5) +
        (COALESCE(c.qtd_comentarios, 0) * 2) +
        (COALESCE(f.qtd_favoritos, 0) * 3) +
        (COALESCE(v.upvotes, 0) - COALESCE(v.downvotes, 0)) +
        (COALESCE(q.viewcount, 0) * 0.01)
        )::numeric(12,2) AS engajamento_score
FROM posts q
         LEFT JOIN answers a   ON a.question_id = q.id
         LEFT JOIN comments_q c ON c.question_id = q.id
         LEFT JOIN votes_q v   ON v.question_id = q.id
         LEFT JOIN favorites f ON f.question_id = q.id
WHERE q.posttypeid = 1
  AND q.creationdate >= CAST(:data_inicio AS timestamp)
  AND q.creationdate < CAST(:data_fim AS timestamp)
  AND q.tags ILIKE '%<' || :tag || '>%'
ORDER BY engajamento_score DESC
LIMIT 10;

-- before indexes
-- Limit  (cost=1763308.11..1763308.13 rows=10 width=131) (actual time=69124.686..69170.076 rows=10 loops=1)
--   ->  Sort  (cost=1763308.11..1763312.81 rows=1882 width=131) (actual time=68845.645..68891.006 rows=10 loops=1)
-- "        Sort Key: ((((((((COALESCE((count(*)), '0'::bigint) * 5) + (COALESCE((count(*)), '0'::bigint) * 2)) + (COALESCE((count(*)), '0'::bigint) * 3)) + (COALESCE((sum(CASE WHEN (votes.votetypeid = 2) THEN 1 ELSE 0 END)), '0'::bigint) - COALESCE((sum(CASE WHEN (votes.votetypeid = 3) THEN 1 ELSE 0 END)), '0'::bigint))))::numeric + ((COALESCE(q.viewcount, 0))::numeric * 0.01)))::numeric(12,2)) DESC"
--         Sort Method: top-N heapsort  Memory: 28kB
--         ->  Merge Left Join  (cost=938707.87..1763267.44 rows=1882 width=131) (actual time=58202.935..68875.548 rows=9039 loops=1)
--               Merge Cond: (q.id = votes_1.postid)
--               ->  Merge Left Join  (cost=828018.08..1652511.73 rows=1882 width=99) (actual time=58016.048..68658.672 rows=9039 loops=1)
--                     Merge Cond: (q.id = votes.postid)
--                     ->  Gather Merge  (cost=378390.97..1059224.53 rows=1882 width=83) (actual time=22063.286..27868.716 rows=9039 loops=1)
--                           Workers Planned: 2
--                           Workers Launched: 2
--                           ->  Merge Left Join  (cost=377390.95..1058007.28 rows=784 width=83) (actual time=21928.218..25848.964 rows=3013 loops=3)
--                                 Merge Cond: (q.id = comments.postid)
--                                 ->  Merge Left Join  (cost=377390.52..922446.65 rows=784 width=75) (actual time=11472.211..13172.805 rows=3013 loops=3)
--                                       Merge Cond: (q.id = posts.parentid)
--                                       ->  Sort  (cost=377390.09..377392.05 rows=784 width=67) (actual time=463.265..468.036 rows=3013 loops=3)
--                                             Sort Key: q.id
--                                             Sort Method: quicksort  Memory: 355kB
--                                             Worker 0:  Sort Method: quicksort  Memory: 367kB
--                                             Worker 1:  Sort Method: quicksort  Memory: 368kB
--                                             ->  Parallel Seq Scan on posts q  (cost=0.00..377352.40 rows=784 width=67) (actual time=236.699..458.465 rows=3013 loops=3)
--                                                   Filter: ((creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone) AND ((tags)::text ~~* '%<java>%'::text) AND (posttypeid = 1))
--                                                   Rows Removed by Filter: 1223883
--                                       ->  GroupAggregate  (cost=0.43..540128.37 rows=393874 width=12) (actual time=0.145..11347.412 rows=845011 loops=3)
--                                             Group Key: posts.parentid
--                                             ->  Index Scan using posts_parentid on posts  (cost=0.43..523229.32 rows=2592063 width=4) (actual time=0.088..6429.304 rows=2175420 loops=3)
--                                                   Filter: (posttypeid = 2)
--                                 ->  GroupAggregate  (cost=0.43..126213.83 rows=747460 width=12) (actual time=0.075..10792.680 rows=1165329 loops=3)
--                                       Group Key: comments.postid
--                                       ->  Index Only Scan using comments_postid_creationdate on comments  (cost=0.43..101971.76 rows=3353493 width=4) (actual time=0.051..4589.184 rows=2664918 loops=3)
--                                             Heap Fetches: 0
--                     ->  Finalize GroupAggregate  (cost=449627.10..586650.06 rows=530378 width=20) (actual time=17188.832..36860.865 rows=2735418 loops=1)
--                           Group Key: votes.postid
--                           ->  Gather Merge  (cost=449627.10..573390.61 rows=1060756 width=20) (actual time=17188.732..27004.438 rows=3986773 loops=1)
--                                 Workers Planned: 2
--                                 Workers Launched: 2
--                                 ->  Sort  (cost=448627.08..449953.03 rows=530378 width=20) (actual time=17107.894..19219.377 rows=1329659 loops=3)
--                                       Sort Key: votes.postid
--                                       Sort Method: external merge  Disk: 48328kB
--                                       Worker 0:  Sort Method: external merge  Disk: 47784kB
--                                       Worker 1:  Sort Method: external merge  Disk: 48008kB
--                                       ->  Partial HashAggregate  (cost=351209.15..387318.99 rows=530378 width=20) (actual time=10979.235..14297.587 rows=1442633 loops=3)
--                                             Group Key: votes.postid
--                                             Planned Partitions: 8  Batches: 49  Memory Usage: 8281kB  Disk Usage: 79368kB
--                                             Worker 0:  Batches: 45  Memory Usage: 8281kB  Disk Usage: 73016kB
--                                             Worker 1:  Batches: 45  Memory Usage: 8281kB  Disk Usage: 73072kB
--                                             ->  Parallel Seq Scan on votes  (cost=0.00..99831.75 rows=3943175 width=6) (actual time=0.022..5255.639 rows=3154540 loops=3)
--               ->  GroupAggregate  (cost=110689.79..110689.81 rows=1 width=12) (actual time=186.842..187.064 rows=0 loops=1)
--                     Group Key: votes_1.postid
--                     ->  Sort  (cost=110689.79..110689.80 rows=1 width=4) (actual time=186.839..187.057 rows=0 loops=1)
--                           Sort Key: votes_1.postid
--                           Sort Method: quicksort  Memory: 25kB
--                           ->  Gather  (cost=1000.00..110689.78 rows=1 width=4) (actual time=186.827..187.039 rows=0 loops=1)
--                                 Workers Planned: 2
--                                 Workers Launched: 2
--                                 ->  Parallel Seq Scan on votes votes_1  (cost=0.00..109689.68 rows=1 width=4) (actual time=172.181..172.183 rows=0 loops=3)
--                                       Filter: (votetypeid = 5)
--                                       Rows Removed by Filter: 3154540
-- Planning Time: 0.606 ms
-- JIT:
--   Functions: 119
-- "  Options: Inlining true, Optimization true, Expressions true, Deforming true"
-- "  Timing: Generation 8.377 ms (Deform 2.947 ms), Inlining 389.569 ms, Optimization 449.788 ms, Emission 353.940 ms, Total 1201.674 ms"
-- Execution Time: 69205.645 ms



-- after indexes
-- Limit  (cost=1007965.75..1007965.78 rows=10 width=131) (actual time=57091.072..57091.162 rows=10 loops=1)
--   ->  Sort  (cost=1007965.75..1007970.46 rows=1882 width=131) (actual time=56879.912..56879.975 rows=10 loops=1)
-- "        Sort Key: ((((((((COALESCE((count(*)), '0'::bigint) * 5) + (COALESCE((count(*)), '0'::bigint) * 2)) + (COALESCE((count(*)), '0'::bigint) * 3)) + (COALESCE((sum(CASE WHEN (votes.votetypeid = 2) THEN 1 ELSE 0 END)), '0'::bigint) - COALESCE((sum(CASE WHEN (votes.votetypeid = 3) THEN 1 ELSE 0 END)), '0'::bigint))))::numeric + ((COALESCE(q.viewcount, 0))::numeric * 0.01)))::numeric(12,2)) DESC"
--         Sort Method: top-N heapsort  Memory: 28kB
--         ->  Merge Left Join  (cost=10715.96..1007925.08 rows=1882 width=131) (actual time=45507.734..56863.818 rows=9039 loops=1)
--               Merge Cond: (q.id = votes_1.postid)
--               ->  Merge Left Join  (cost=10708.41..1007851.62 rows=1882 width=99) (actual time=45474.044..56801.132 rows=9039 loops=1)
--                     Merge Cond: (q.id = votes.postid)
--                     ->  Merge Left Join  (cost=10707.98..666194.00 rows=1882 width=83) (actual time=18779.499..24619.181 rows=9039 loops=1)
--                           Merge Cond: (q.id = comments.postid)
--                           ->  Merge Left Join  (cost=10707.55..555770.33 rows=1882 width=75) (actual time=10098.644..12829.465 rows=9039 loops=1)
--                                 Merge Cond: (q.id = posts.parentid)
--                                 ->  Sort  (cost=10707.12..10711.82 rows=1882 width=67) (actual time=663.162..675.848 rows=9039 loops=1)
--                                       Sort Key: q.id
--                                       Sort Method: quicksort  Memory: 1184kB
--                                       ->  Bitmap Heap Scan on posts q  (cost=3473.45..10604.75 rows=1882 width=67) (actual time=582.507..649.346 rows=9039 loops=1)
--                                             Recheck Cond: (((tags)::text ~~* '%<java>%'::text) AND (posttypeid = 1) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                             Rows Removed by Index Recheck: 40535
--                                             Heap Blocks: exact=3980 lossy=4302
--                                             ->  BitmapAnd  (cost=3473.45..3473.45 rows=1882 width=0) (actual time=581.516..581.523 rows=0 loops=1)
--                                                   ->  Bitmap Index Scan on idx_posts_q5_tags_trgm  (cost=0.00..487.81 rows=64814 width=0) (actual time=570.731..570.732 rows=83909 loops=1)
--                                                         Index Cond: ((tags)::text ~~* '%<java>%'::text)
--                                                   ->  Bitmap Index Scan on idx_posts_q5_question_creationdate  (cost=0.00..2984.45 rows=106882 width=0) (actual time=7.743..7.744 rows=122319 loops=1)
--                                                         Index Cond: ((posttypeid = 1) AND (creationdate >= '2010-07-01 00:00:00'::timestamp without time zone) AND (creationdate < '2010-08-31 00:00:00'::timestamp without time zone))
--                                 ->  GroupAggregate  (cost=0.43..540128.37 rows=393874 width=12) (actual time=0.126..10856.411 rows=930552 loops=1)
--                                       Group Key: posts.parentid
--                                       ->  Index Scan using posts_parentid on posts  (cost=0.43..523229.32 rows=2592063 width=4) (actual time=0.039..6097.286 rows=2348168 loops=1)
--                                             Filter: (posttypeid = 2)
--                           ->  GroupAggregate  (cost=0.43..101071.89 rows=747460 width=12) (actual time=0.083..10018.464 rows=1278864 loops=1)
--                                 Group Key: comments.postid
--                                 ->  Index Only Scan using idx_comments_q5_postid on comments  (cost=0.43..76829.83 rows=3353493 width=4) (actual time=0.056..4152.429 rows=2945805 loops=1)
--                                       Heap Fetches: 0
--                     ->  GroupAggregate  (cost=0.43..335020.48 rows=530378 width=20) (actual time=0.052..28442.708 rows=2735418 loops=1)
--                           Group Key: votes.postid
--                           ->  Index Only Scan using idx_votes_q5_postid_votetype on votes  (cost=0.43..211421.46 rows=9463619 width=6) (actual time=0.029..12409.293 rows=8867435 loops=1)
--                                 Heap Fetches: 0
--               ->  GroupAggregate  (cost=7.55..7.57 rows=1 width=12) (actual time=33.641..33.648 rows=0 loops=1)
--                     Group Key: votes_1.postid
--                     ->  Sort  (cost=7.55..7.55 rows=1 width=4) (actual time=33.637..33.640 rows=0 loops=1)
--                           Sort Key: votes_1.postid
--                           Sort Method: quicksort  Memory: 25kB
--                           ->  Index Only Scan using idx_votes_q4_type_creationdate_postid on votes votes_1  (cost=0.56..7.54 rows=1 width=4) (actual time=33.622..33.623 rows=0 loops=1)
--                                 Index Cond: (votetypeid = 5)
--                                 Heap Fetches: 0
-- Planning Time: 6.875 ms
-- JIT:
--   Functions: 37
-- "  Options: Inlining true, Optimization true, Expressions true, Deforming true"
-- "  Timing: Generation 2.827 ms (Deform 1.103 ms), Inlining 10.204 ms, Optimization 113.270 ms, Emission 87.879 ms, Total 214.179 ms"
-- Execution Time: 57094.376 ms



-- Q6

explain analyze
SELECT
    u.id,
    u.displayname,
    SUM(CASE WHEN b.class = 1 THEN 1 ELSE 0 END) AS bronze,
    SUM(CASE WHEN b.class = 2 THEN 1 ELSE 0 END) AS silver,
    SUM(CASE WHEN b.class = 3 THEN 1 ELSE 0 END) AS gold,
    COUNT(*) AS total_badges
FROM users u
         JOIN badges b ON b.userid = u.id
WHERE b.date >= CAST(:data_inicio AS timestamp)
  AND b.date < CAST(:data_fim AS timestamp)

GROUP BY u.id, u.displayname
ORDER BY gold DESC, silver DESC, bronze DESC, total_badges DESC
LIMIT 10;

-- before indexes
-- Limit  (cost=47761.04..47761.07 rows=10 width=45) (actual time=3042.802..3048.648 rows=10 loops=1)
--   ->  Sort  (cost=47761.04..48068.65 rows=123043 width=45) (actual time=3042.798..3048.615 rows=10 loops=1)
-- "        Sort Key: (sum(CASE WHEN (b.class = 3) THEN 1 ELSE 0 END)) DESC, (sum(CASE WHEN (b.class = 2) THEN 1 ELSE 0 END)) DESC, (sum(CASE WHEN (b.class = 1) THEN 1 ELSE 0 END)) DESC, (count(*)) DESC"
--         Sort Method: top-N heapsort  Memory: 26kB
--         ->  Finalize GroupAggregate  (cost=29088.59..45102.13 rows=123043 width=45) (actual time=2401.422..2959.225 rows=56569 loops=1)
--               Group Key: u.id
--               ->  Gather Merge  (cost=29088.59..42590.00 rows=102536 width=45) (actual time=2401.389..2742.173 rows=80788 loops=1)
--                     Workers Planned: 2
--                     Workers Launched: 2
--                     ->  Partial GroupAggregate  (cost=28088.57..29754.78 rows=51268 width=45) (actual time=2383.757..2560.299 rows=26929 loops=3)
--                           Group Key: u.id
--                           ->  Sort  (cost=28088.57..28216.74 rows=51268 width=15) (actual time=2383.741..2448.085 rows=40167 loops=3)
--                                 Sort Key: u.id
--                                 Sort Method: quicksort  Memory: 2938kB
--                                 Worker 0:  Sort Method: quicksort  Memory: 2914kB
--                                 Worker 1:  Sort Method: quicksort  Memory: 2904kB
--                                 ->  Parallel Hash Join  (cost=8247.48..24077.93 rows=51268 width=15) (actual time=1551.913..2319.132 rows=40167 loops=3)
--                                       Hash Cond: (b.userid = u.id)
--                                       ->  Parallel Seq Scan on badges b  (cost=0.00..15695.88 rows=51268 width=6) (actual time=1191.514..1836.552 rows=40167 loops=3)
--                                             Filter: ((date >= '2010-07-01 00:00:00'::timestamp without time zone) AND (date < '2010-08-31 00:00:00'::timestamp without time zone))
--                                             Rows Removed by Filter: 325907
--                                       ->  Parallel Hash  (cost=6692.21..6692.21 rows=124421 width=13) (actual time=358.516..358.521 rows=99537 loops=3)
--                                             Buckets: 524288  Batches: 1  Memory Usage: 18496kB
--                                             ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=0.026..174.238 rows=99537 loops=3)
-- Planning Time: 80.459 ms
-- Execution Time: 3048.724 ms


-- after indexes
-- Limit  (cost=44823.80..44823.83 rows=10 width=45) (actual time=1295.390..1301.356 rows=10 loops=1)
--   ->  Sort  (cost=44823.80..45131.41 rows=123043 width=45) (actual time=1295.383..1301.322 rows=10 loops=1)
-- "        Sort Key: (sum(CASE WHEN (b.class = 3) THEN 1 ELSE 0 END)) DESC, (sum(CASE WHEN (b.class = 2) THEN 1 ELSE 0 END)) DESC, (sum(CASE WHEN (b.class = 1) THEN 1 ELSE 0 END)) DESC, (count(*)) DESC"
--         Sort Method: top-N heapsort  Memory: 26kB
--         ->  Finalize GroupAggregate  (cost=26151.35..42164.89 rows=123043 width=45) (actual time=654.181..1212.785 rows=56569 loops=1)
--               Group Key: u.id
--               ->  Gather Merge  (cost=26151.35..39652.76 rows=102536 width=45) (actual time=654.157..995.586 rows=82009 loops=1)
--                     Workers Planned: 2
--                     Workers Launched: 2
--                     ->  Partial GroupAggregate  (cost=25151.33..26817.54 rows=51268 width=45) (actual time=636.937..813.894 rows=27336 loops=3)
--                           Group Key: u.id
--                           ->  Sort  (cost=25151.33..25279.50 rows=51268 width=15) (actual time=636.919..701.438 rows=40167 loops=3)
--                                 Sort Key: u.id
--                                 Sort Method: quicksort  Memory: 2930kB
--                                 Worker 0:  Sort Method: quicksort  Memory: 2914kB
--                                 Worker 1:  Sort Method: quicksort  Memory: 2912kB
--                                 ->  Parallel Hash Join  (cost=11405.09..21140.69 rows=51268 width=15) (actual time=361.585..566.298 rows=40167 loops=3)
--                                       Hash Cond: (b.userid = u.id)
--                                       ->  Parallel Bitmap Heap Scan on badges b  (cost=3157.62..12758.64 rows=51268 width=6) (actual time=6.462..75.755 rows=40167 loops=3)
--                                             Recheck Cond: ((date >= '2010-07-01 00:00:00'::timestamp without time zone) AND (date < '2010-08-31 00:00:00'::timestamp without time zone))
--                                             Heap Blocks: exact=347
--                                             ->  Bitmap Index Scan on idx_badges_q6_date_user  (cost=0.00..3126.86 rows=123043 width=0) (actual time=6.254..6.255 rows=120500 loops=1)
--                                                   Index Cond: ((date >= '2010-07-01 00:00:00'::timestamp without time zone) AND (date < '2010-08-31 00:00:00'::timestamp without time zone))
--                                       ->  Parallel Hash  (cost=6692.21..6692.21 rows=124421 width=13) (actual time=353.297..353.301 rows=99537 loops=3)
--                                             Buckets: 524288  Batches: 1  Memory Usage: 18464kB
--                                             ->  Parallel Seq Scan on users u  (cost=0.00..6692.21 rows=124421 width=13) (actual time=0.038..171.843 rows=99537 loops=3)
-- Planning Time: 0.473 ms
-- Execution Time: 1301.455 ms

