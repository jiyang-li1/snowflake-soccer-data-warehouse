-- Create the SOCCER database and one schema per processing layer.
CREATE DATABASE IF NOT EXISTS soccer;

USE DATABASE soccer;

CREATE SCHEMA IF NOT EXISTS land;

CREATE SCHEMA IF NOT EXISTS raw;

CREATE SCHEMA IF NOT EXISTS clean;

CREATE SCHEMA IF NOT EXISTS consumption;
