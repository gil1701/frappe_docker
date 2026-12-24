from pathlib import Path
from unittest.mock import call, patch

from patches.flow_tool_schema_logging import log_tool_schemas
from patches.install_flow_tool_schema_logging import install


def test_log_tool_schemas_only_logs_sanitized_fields():
	payload = {
		"messages": [{"content": "private prompt"}],
		"tools": [
			{
				"type": "function",
				"function": {
					"name": "invalid_tool",
					"parameters": {"type": "object", "secret": "private schema"},
				},
			},
			{
				"type": "function",
				"name": "valid_tool",
				"parameters": {"type": "object", "properties": {}},
			},
		],
	}

	with patch("patches.flow_tool_schema_logging.logger") as logger:
		log_tool_schemas(payload)

	assert logger.warning.call_args_list == [
		call(
			"Flow tool schema: index=%d name=%r has_parameters_properties=%s",
			1,
			"invalid_tool",
			False,
		),
		call(
			"Flow tool schema: index=%d name=%r has_parameters_properties=%s",
			2,
			"valid_tool",
			True,
		),
	]


def test_installer_adds_idempotent_http_400_logging(tmp_path: Path):
	provider_api = tmp_path / "provider_api.py"
	provider_api.write_text(
		"from flow_harness.model.retry import run_with_retries\n"
		"\n"
		"class Provider:\n"
		"\tasync def send(self, response, payload):\n"
		"\t\ttry:\n"
		"\t\t\tif not response.is_success:\n"
		"\t\t\t\tbody = await response.aread()\n"
		"\t\t\t\traise RuntimeError(body)\n"
		"\t\texcept RuntimeError:\n"
		"\t\t\treturn\n",
		encoding="utf-8",
	)

	install(provider_api)
	patched_source = provider_api.read_text(encoding="utf-8")
	compile(patched_source, str(provider_api), "exec")
	install(provider_api)

	assert provider_api.read_text(encoding="utf-8") == patched_source
	assert "from flow_harness.model.flow_tool_schema_logging import log_tool_schemas" in patched_source
	assert "if response.status_code == 400:" in patched_source
	assert "log_tool_schemas(payload)" in patched_source