import sys
from pathlib import Path

HOOK_MARKER = "# frappe-docker: restart Flow Server after migrate"
HOOK_CALLBACK = "frappe.flow.flow_server_restart.restart_after_migrate"


def register_after_migrate(hooks_file: Path) -> None:
	contents = hooks_file.read_text(encoding="utf-8")
	if HOOK_MARKER in contents:
		return

	hook_registration = f'''{HOOK_MARKER}
_frappe_docker_after_migrate = globals().get("after_migrate", [])
if isinstance(_frappe_docker_after_migrate, str):
	_frappe_docker_after_migrate = [_frappe_docker_after_migrate]
elif not _frappe_docker_after_migrate:
	_frappe_docker_after_migrate = []
after_migrate = [*_frappe_docker_after_migrate, "{HOOK_CALLBACK}"]
del _frappe_docker_after_migrate
'''
	hooks_file.write_text(f"{contents.rstrip()}\n\n{hook_registration}", encoding="utf-8")


if __name__ == "__main__":
	register_after_migrate(Path(sys.argv[1]))