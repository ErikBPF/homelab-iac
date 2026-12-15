-- Only enabled Harbor robots. Omit identities and credential material at source.
BEGIN READ ONLY;
SET LOCAL statement_timeout = '5s';
SELECT json_build_object('harbor', COALESCE(json_agg(json_build_object(
    'collected_at', floor(extract(epoch FROM transaction_timestamp()))::bigint,
    'expires_at', CASE WHEN expiresat > 0 THEN expiresat END,
    'never_expires', (expiresat = -1 AND duration = -1) IS TRUE
) ORDER BY id), '[]'::json))
FROM public.robot WHERE NOT disabled;
ROLLBACK;
