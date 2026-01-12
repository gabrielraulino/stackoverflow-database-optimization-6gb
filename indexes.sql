-- create indexes
-- Q1
CREATE INDEX IF NOT EXISTS idx_posts_q1_posttype_creationdate
    ON posts (posttypeid, creationdate);


CREATE INDEX idx_posts_q1_tags_trgm_q
    ON posts USING gin (tags gin_trgm_ops)
    WHERE posttypeid = 1;


-- Q2

CREATE INDEX IF NOT EXISTS idx_posts_q2_owner_creationdate
    ON posts (owneruserid, creationdate)
    WHERE owneruserid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_comments_q2_user_creationdate
    ON comments (userid, creationdate)
    WHERE userid IS NOT NULL;

-- Q3

CREATE INDEX IF NOT EXISTS idx_posts_q3_type_owner_creationdate
    ON posts (posttypeid, owneruserid, creationdate)
    WHERE owneruserid IS NOT NULL;

-- Q4
CREATE INDEX IF NOT EXISTS idx_votes_q4_type_creationdate_postid
    ON votes (votetypeid, creationdate, postid);

CREATE INDEX IF NOT EXISTS idx_posts_q4_owneruserid
    ON posts (owneruserid)
    WHERE owneruserid IS NOT NULL;

-- Q5
CREATE INDEX IF NOT EXISTS idx_posts_q5_question_creationdate
    ON posts (posttypeid, creationdate);

CREATE INDEX IF NOT EXISTS idx_posts_q5_tags_trgm
    ON posts USING gin (tags gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_posts_q5_answers_parentid
    ON posts (parentid)
    WHERE posttypeid = 2 AND parentid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_votes_q5_postid_votetype
    ON votes (postid, votetypeid);

CREATE INDEX IF NOT EXISTS idx_comments_q5_postid
    ON comments (postid);


-- Q6
CREATE INDEX IF NOT EXISTS idx_badges_q6_user_date
    ON badges (userid, date);

CREATE INDEX IF NOT EXISTS idx_badges_q6_date_user
    ON badges (date, userid);



