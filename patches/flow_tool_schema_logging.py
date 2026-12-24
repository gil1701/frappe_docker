import logging
from collections.abc import Mapping
from typing import Any

logger = logging.getLogger(__name__)


def log_tool_schemas(payload: Mapping[str, Any]) -> None:
	tools = payload.get("tools")
	if not isinstance(tools, list):
		return

	for index, tool in enumerate(tools, start=1):
		if not isinstance(tool, Mapping):
			continue

		function = tool.get("function")
		if not isinstance(function, Mapping):
			function = tool
		parameters = function.get("parameters")
		properties = parameters.get("properties") if isinstance(parameters, Mapping) else None
		logger.warning(
			"Flow tool schema: index=%d name=%r has_parameters_properties=%s",
			index,
			function.get("name"),
			isinstance(properties, Mapping),
		)