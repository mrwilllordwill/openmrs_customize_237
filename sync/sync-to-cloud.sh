#!/bin/bash
# =================================================================
#  OpenMRS periodic cloud sync — MariaDB / MySQL version
#  Runs every 6 hours. Skips silently when offline.
#  First run creates the full schema + data in the cloud.
#  Every subsequent run overwrites cloud with the latest local copy.
# =================================================================

DATE=$(date '+%Y-%m-%d %H:%M:%S')
DUMP_FILE="/tmp/openmrs_$(date '+%Y%m%d_%H%M%S').sql"

echo "[$DATE] --- sync cycle starting ---"

# ------------------------------------------------------------------
# 1.  Check internet before doing anything
# ------------------------------------------------------------------
if ! curl -s --connect-timeout 5 https://google.com > /dev/null 2>&1; then
    echo "[$DATE] OFFLINE — no internet. Skipping, retry in 6 hours."
    exit 0
fi
echo "[$DATE] ONLINE — internet confirmed."

# ------------------------------------------------------------------
# 2.  Dump local MariaDB  (schema + all data in one file)
#     --single-transaction  →  consistent snapshot without locking tables
#     --add-drop-table      →  cloud tables are replaced cleanly each run
#     --routines            →  includes stored procedures
#     --triggers            →  includes triggers
#     --no-tablespaces      →  avoids permission errors on some setups
# ------------------------------------------------------------------
mysqldump \
    --host="$LOCAL_DB_HOST" \
    --port="${LOCAL_DB_PORT:-3306}" \
    --user="$LOCAL_DB_USER" \
    --password="$LOCAL_DB_PASS" \
    --single-transaction \
    --add-drop-table \
    --routines \
    --triggers \
    --no-tablespaces \
    --column-statistics=0 \
    "$LOCAL_DB_NAME" > "$DUMP_FILE"

if [ $? -ne 0 ]; then
    echo "[$DATE] FAILED — could not dump local MariaDB."
    rm -f "$DUMP_FILE"
    exit 1
fi

DUMP_SIZE=$(du -sh "$DUMP_FILE" | cut -f1)
echo "[$DATE] Local database dumped ($DUMP_SIZE). Uploading to cloud..."

# ------------------------------------------------------------------
# 3.  Restore the dump to the cloud MySQL database on Railway
#     --ssl-mode=REQUIRED  →  Railway enforces encrypted connections
# ------------------------------------------------------------------
mysql \
    --host="$CLOUD_DB_HOST" \
    --port="${CLOUD_DB_PORT:-3306}" \
    --user="$CLOUD_DB_USER" \
    --password="$CLOUD_DB_PASS" \
    --protocol=tcp \
    --ssl-mode=REQUIRED \
    "$CLOUD_DB_NAME" < "$DUMP_FILE"

if [ $? -eq 0 ]; then
    echo "[$DATE] SUCCESS — cloud backup updated ($DUMP_SIZE transferred)."
    rm -f "$DUMP_FILE"
else
    echo "[$DATE] FAILED — cloud restore error. Check Railway credentials."
    rm -f "$DUMP_FILE"
    exit 1
fi