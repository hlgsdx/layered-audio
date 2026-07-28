-- Layered Audio Drift schema v1 snapshot.
-- 说明：项目轨道删除不级联删除 media_assets；project_id + track_order 唯一。
CREATE TABLE projects (
  id TEXT NOT NULL PRIMARY KEY,
  title TEXT NOT NULL,
  master_volume REAL NOT NULL DEFAULT 1.0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  last_opened_at INTEGER NOT NULL
);

CREATE TABLE media_assets (
  id TEXT NOT NULL PRIMARY KEY,
  managed_locator TEXT NOT NULL,
  original_name TEXT NOT NULL,
  extension TEXT NOT NULL,
  mime_type TEXT,
  byte_size INTEGER NOT NULL,
  original_modified_at INTEGER,
  imported_at INTEGER NOT NULL,
  known_duration_millis INTEGER,
  cleanup_state TEXT NOT NULL DEFAULT 'available'
);

CREATE TABLE project_tracks (
  id TEXT NOT NULL PRIMARY KEY,
  project_id TEXT NOT NULL REFERENCES projects(id),
  media_asset_id TEXT NOT NULL REFERENCES media_assets(id),
  title TEXT NOT NULL,
  track_order INTEGER NOT NULL,
  track_volume REAL NOT NULL DEFAULT 1.0,
  muted INTEGER NOT NULL DEFAULT 0,
  saved_position_millis INTEGER NOT NULL DEFAULT 0,
  completed INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  UNIQUE (project_id, track_order)
);

CREATE TABLE schema_metadata (
  schema_version INTEGER NOT NULL PRIMARY KEY,
  application_version TEXT NOT NULL,
  migrated_at INTEGER NOT NULL
);
