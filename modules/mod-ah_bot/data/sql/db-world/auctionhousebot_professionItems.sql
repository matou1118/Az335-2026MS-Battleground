-- Idempotent no-op. The table auctionhousebot_professionitems already exists on this server 
-- with its data (3660 rows) from the pre-upgrade mod-ahbot build.
-- The original dump used CREATE TABLE without IF NOT EXISTS and aborted the updater.
SELECT 1;

