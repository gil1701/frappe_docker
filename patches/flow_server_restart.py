import subprocess


def restart_after_migrate():
	subprocess.run(
		[
			"supervisorctl",
			"-c",
			"/etc/supervisor/flow-server.conf",
			"restart",
			"flow-server",
		],
		check=True,
	)