from rest_framework.views import exception_handler


def consistent_exception_handler(exc, context):
    """
    Wraps DRF error responses into a consistent JSON envelope so Flutter
    and API clients always receive predictable `detail` and `errors` fields.
    """
    response = exception_handler(exc, context)
    if response is None:
        return None

    data = response.data
    if isinstance(data, dict) and "detail" in data and len(data) == 1:
        formatted = {
            "detail": str(data["detail"]),
            "errors": {},
        }
    elif isinstance(data, dict):
        formatted = {
            "detail": str(data.get("detail", "Validation or request error.")),
            "errors": {k: v for k, v in data.items() if k != "detail"},
        }
    elif isinstance(data, list):
        formatted = {
            "detail": str(data[0]) if data else "Request error.",
            "errors": {"non_field_errors": data},
        }
    else:
        formatted = {
            "detail": str(data),
            "errors": {},
        }

    response.data = formatted
    return response
