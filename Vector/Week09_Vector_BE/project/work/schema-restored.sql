-- For a NEW disposable DB: apply work/bookdb-schema.sql and work/week06-schema.sql first.
-- Existing DB: back up first; skip ALTER statements for columns that already exist.
ALTER TABLE members ADD COLUMN created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE ratings ADD COLUMN comment TEXT NULL;
CREATE TABLE IF NOT EXISTS favorites (
 id INT NOT NULL AUTO_INCREMENT,
 member_id INT NOT NULL,
 movie_id INT NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY(id),
 CONSTRAINT uq_favorites_member_movie UNIQUE(member_id,movie_id),
 CONSTRAINT fk_favorites_member FOREIGN KEY(member_id) REFERENCES members(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
