import time
import functools
from automation.config.config import Config
from automation.utils.logger import logger

def retry_on_failure(max_retries=None, backoff=None):
    """Decorator to retry flaky test functions upon failure."""
    if max_retries is None:
        max_retries = Config.MAX_RETRIES
    if backoff is None:
        backoff = Config.RETRY_BACKOFF

    def decorator(func):
        @functools.wraps(func)
        def wrapper(*args, **kwargs):
            attempts = 0
            while attempts <= max_retries:
                try:
                    return func(*args, **kwargs)
                except Exception as e:
                    attempts += 1
                    if attempts > max_retries:
                        logger.error(f"Function {func.__name__} failed after {max_retries} retries: {e}")
                        raise e
                    logger.warning(f"Function {func.__name__} attempt {attempts} failed with {e}. Retrying in {backoff * attempts}s...")
                    time.sleep(backoff * attempts)
        return wrapper
    return decorator
