-- Rollback of the 60% quest-drop floor, as applied 2026-12-21 18:58:15 after the 2026-12 update.
-- One UPDATE per raised row, with the value it had just before. Apply: sudo mysql acore_world < this file
UPDATE acore_world.creature_loot_template SET Chance=33 WHERE Entry=31346 AND Item=42108 AND Reference=0 AND GroupId=0;
