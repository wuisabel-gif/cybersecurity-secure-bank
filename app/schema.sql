-- Run once on blueserver:  sudo mysql < schema.sql
CREATE DATABASE IF NOT EXISTS bank CHARACTER SET utf8mb4;
USE bank;

CREATE TABLE IF NOT EXISTS accounts (
  id        INT AUTO_INCREMENT PRIMARY KEY,
  username  VARCHAR(255) NOT NULL UNIQUE,
  pass_hash VARCHAR(255) NOT NULL,
  balance   DECIMAL(20,2) NOT NULL DEFAULT 0
);

-- App DB user (change the password, then update db.php).
CREATE USER IF NOT EXISTS 'bankapp'@'localhost' IDENTIFIED BY 'CHANGE_ME';
GRANT SELECT, INSERT, UPDATE, DELETE ON bank.* TO 'bankapp'@'localhost';
FLUSH PRIVILEGES;
