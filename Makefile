EXTENSION = pgq
DATA = sql/pgq--0.0.1.sql
PGFILEDESC = "PGQ - Postgres Queue Extension"

PG_CONFIG = pg_config
PGXS := $(shell $(PG_CONFIG) --pgxs)
include $(PGXS)
