-- One row per hourly fetch run.
select
    run_id,
    hour_utc::timestamp as hour_utc,
    status,
    tries,
    row_count,
    error
from {{ read_store('data/logs/*/*/*/*.json', {
    'run_id': 'varchar', 'hour_utc': 'varchar', 'status': 'varchar',
    'tries': 'integer', 'row_count': 'integer', 'error': 'varchar'}) }}
