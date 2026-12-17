from pathlib import Path

runner = Path.home() / "sc-dc-padring-osu1/examples/run_chip_top.py"

source = runner.read_text()

assert source.count("\nproject.run()") == 1

addition = """
from siliconcompiler.tools.openroad.global_placement import GlobalPlacementTask

task = GlobalPlacementTask.find_task(project)
task.set_openroad_gpltimingdriven(False, step="place.global", index=0)

print("GLOBAL PLACEMENT TIMING DRIVEN: DISABLED", flush=True)

project.run()
"""

source = source.replace("\nproject.run()", addition)

exec(
    compile(source, str(runner), "exec"),
    {"__file__": str(runner), "__name__": "__main__"}
)
