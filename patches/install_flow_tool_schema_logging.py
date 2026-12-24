import sys
from pathlib import Path

IMPORT_MARKER = "# frappe-docker: sanitized Flow tool schema logger"
CALL_MARKER = "# frappe-docker: log sanitized Flow tool schemas on HTTP 400"
IMPORT_ANCHOR = "from flow_harness.model.retry import run_with_retries\n"
ERROR_ANCHOR = "\t\t\tif not response.is_success:\n"


def install(provider_api: Path) -> None:
	source = provider_api.read_text(encoding="utf-8")
	import_installed = IMPORT_MARKER in source
	call_installed = CALL_MARKER in source
	if import_installed and call_installed:
		return
	if import_installed or call_installed:
		raise RuntimeError("Flow tool schema logging patch is only partially installed")
	if source.count(IMPORT_ANCHOR) != 1:
		raise RuntimeError(f"Could not find a unique import location in {provider_api}")
	if source.count(ERROR_ANCHOR) != 1:
		raise RuntimeError(f"Could not find a unique HTTP error location in {provider_api}")

	source = source.replace(
		IMPORT_ANCHOR,
		f"{IMPORT_ANCHOR}\n{IMPORT_MARKER}\n"
		"from flow_harness.model.flow_tool_schema_logging import log_tool_schemas\n",
		1,
	)
	source = source.replace(
		ERROR_ANCHOR,
		f"{ERROR_ANCHOR}"
		"\t\t\t\tif response.status_code == 400:\n"
		f"\t\t\t\t\t{CALL_MARKER}\n"
		"\t\t\t\t\tlog_tool_schemas(payload)\n",
		1,
	)
	provider_api.write_text(source, encoding="utf-8")


if __name__ == "__main__":
	install(Path(sys.argv[1]))