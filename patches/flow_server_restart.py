import subprocess


def restart_after_migrate():
	subprocess.run(["bench", "flow-server", "restart"], check=True)