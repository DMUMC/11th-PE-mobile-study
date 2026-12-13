-- Apply explicitly to a NEW selected database. No runtime schema synchronization.
CREATE TABLE IF NOT EXISTS category (
  id INT NOT NULL AUTO_INCREMENT,
  name VARCHAR(255) NOT NULL,
  PRIMARY KEY (id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS book (
  id INT NOT NULL AUTO_INCREMENT,
  title VARCHAR(255) NOT NULL,
  description VARCHAR(255) NOT NULL,
  isAvailable TINYINT NOT NULL DEFAULT 1,
  category_id INT NULL,
  PRIMARY KEY (id),
  CONSTRAINT fk_book_category FOREIGN KEY (category_id)
    REFERENCES category(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS members (
  id INT NOT NULL AUTO_INCREMENT,
  email VARCHAR(254) NOT NULL,
  nickname VARCHAR(24) NOT NULL,
  password_hash VARCHAR(60) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_members_email (email),
  UNIQUE KEY uq_members_nickname (nickname)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS ratings (
  id INT NOT NULL AUTO_INCREMENT,
  member_id INT NOT NULL,
  movie_id INT NOT NULL,
  score TINYINT NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ratings_member_movie (member_id, movie_id),
  CONSTRAINT fk_ratings_member FOREIGN KEY (member_id) REFERENCES members (id) ON DELETE CASCADE,
  CONSTRAINT chk_ratings_score CHECK (score BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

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
