"""Redact credential-bearing URL queries and the configured USDA key in runtime logs."""
import logging
import os
import re
import traceback


def install_safe_logging(secret_values=None):
    original = logging.getLogRecordFactory()
    if getattr(original, '_nourish_secret_redaction', False):
        return
    secrets = tuple(value for value in (secret_values if secret_values is not None else
                    [os.getenv('FDC_API_KEY', '')]) if value and len(value) >= 8)
    query = re.compile(r'(?i)([?&](?:api_key|api-key|apikey|token|access_token)=)[^&#\s]+')

    def clean(value):
        value = str(value)
        for secret in secrets:
            value = value.replace(secret, '[REDACTED]')
        return query.sub(r'\1[REDACTED]', value)

    def factory(*args, **kwargs):
        record = original(*args, **kwargs)
        try:
            record.msg = clean(record.getMessage())
            record.args = ()
            if record.exc_info:
                record.exc_text = clean(''.join(traceback.format_exception(*record.exc_info)))
                record.exc_info = None
        except Exception:
            # Avoid emitting a possibly credential-bearing message if redaction fails.
            record.msg = '[Log message unavailable after credential redaction]'
            record.args = ()
            record.exc_info = None
            record.exc_text = None
        return record

    factory._nourish_secret_redaction = True
    logging.setLogRecordFactory(factory)
    # Outbound informational URL logs are not needed for account or DB auditing.
    logging.getLogger('httpx').setLevel(logging.WARNING)
    logging.getLogger('httpcore').setLevel(logging.WARNING)
