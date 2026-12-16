ALTER TABLE soccer.clean.match_detail_clean ADD PRIMARY KEY (match_id);
ALTER TABLE soccer.clean.player_clean_tbl ADD PRIMARY KEY (match_id, team_id, player_id);
ALTER TABLE soccer.clean.event_clean_tbl ADD PRIMARY KEY (match_id, event_id);
ALTER TABLE soccer.clean.event_clean_tbl ADD CONSTRAINT fk_event_match
    FOREIGN KEY (match_id) REFERENCES soccer.clean.match_detail_clean (match_id);
