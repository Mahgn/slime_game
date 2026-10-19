#!/usr/bin/env python3
"""Local Godot launcher and validation, independent of parent-project commands."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'output/current_validation'
CHECKS = [
    ('spell_presentation', 'spell_presentation_test'),
    ('spell_aftermath', 'spell_aftermath_test'),
    ('attack_profiles', 'attack_feedback_profiles_test'),
    ('combat_impact', 'combat_impact_test'),
    ('combat_camera', 'combat_camera_test'),
    ('dungeon_creature', 'dungeon_creature_test'),
    ('dungeon_camera', 'dungeon_camera_test'),
    ('dungeon', 'dungeon_route_test'),
    ('dungeon_ink', 'dungeon_ink_test'),
    ('foundation', 'isometric_foundation_test'),
    ('cleanup', 'project_cleanup_test'), ('isometric', 'isometric_test'),
    ('controls', 'hades_controls_test'),
    ('abilities', 'ability_regression_test'), ('movement', 'slime_movement_test'),
    ('whip', 'whip_contact_test'), ('trace', 'slime_trace_edge_test'),
    ('trail_cache', 'slime_trail_cache_test'),
    ('projectile_cache', 'projectile_mesh_cache_test'),
    ('armorer_cache', 'armorer_mesh_cache_test'),
    ('spitter', 'spitter_model_test'), ('save', 'checkpoint_store_test'),
]


def main():
    parser = argparse.ArgumentParser(description='Запуск изометрической игры')
    parser.add_argument('mode', choices=['game', 'editor', 'test', 'capture', 'dungeon_capture'])
    parser.add_argument('--output', type=Path, default=OUTPUT, help='Каталог журналов проверок')
    parser.add_argument('--timeout', type=float, default=240, help='Лимит одной проверки в секундах')
    parser.add_argument('--allow-known-sandbox-errors', action='store_true', help='Отдельно учитывать проверенные ошибки macOS CA и Steam editor settings в sandbox')
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error('--timeout должен быть больше нуля')
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    candidates = [os.environ.get('GODOT_BIN'),
                  str(ROOT / 'output/S0/runtime/godot.exe'),
                  '/Applications/Godot.app/Contents/MacOS/Godot',
                  str(Path.home() / 'Library/Application Support/Steam/steamapps/common/Godot Engine/Godot.app/Contents/MacOS/Godot'),
                  shutil.which('godot'), shutil.which('godot4')]
    binary = next((candidate for candidate in candidates if candidate and Path(candidate).is_file()), None)
    if binary is None:
        parser.exit(2, 'Godot не найден. Задайте GODOT_BIN.\n')
    binary = str(Path(binary).resolve())
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)

    def run(name, command_args, checked=False):
        godot_env = os.environ.copy()
        for category in ('DATA', 'CONFIG', 'CACHE'):
            local_dir = ROOT / '.godot-xdg' / category.lower()
            local_dir.mkdir(parents=True, exist_ok=True)
            godot_env['XDG_' + category + '_HOME'] = str(local_dir)
        command = [binary, '--path', str(ROOT), '--log-file', str(output / (name + '.engine.log')), *command_args]
        try:
            result = subprocess.run(command, cwd=ROOT, env=godot_env, capture_output=checked, text=True,
                                    encoding='utf-8', errors='replace',
                                    timeout=args.timeout if checked else None)
        except subprocess.TimeoutExpired as error:
            def decoded(value):
                return value.decode('utf-8', errors='replace') if isinstance(value, bytes) else (value or '')
            result = subprocess.CompletedProcess(command, 124, decoded(error.stdout),
                                                 decoded(error.stderr) + '\nFAIL timeout\n')
        if checked:
            (output / (name + '.stdout.log')).write_text(result.stdout, encoding='utf-8')
            (output / (name + '.stderr.log')).write_text(result.stderr, encoding='utf-8')
            (output / (name + '.command.json')).write_text(json.dumps({'command': command, 'exitCode': result.returncode}, indent=2) + '\n', encoding='utf-8')
            diagnostic_lines = (result.stdout + result.stderr).splitlines()
            environment_lines = []
            if args.allow_known_sandbox_errors and sys.platform == 'darwin':
                for line in diagnostic_lines:
                    if line == 'ERROR: Condition "ret != noErr" is true. Returning: ""' or (name == 'import' and re.match(r'ERROR: (Cannot save file|Error saving editor settings).*/editor_data/editor_settings-4\.7\.tres', line)):
                        environment_lines.append(line)
            failed = re.search(r'SCRIPT ERROR|Parse Error|^ERROR:|^FAIL[ :]', '\n'.join(line for line in diagnostic_lines if line not in environment_lines), re.M)
            if environment_lines:
                print('KNOWN_ENVIRONMENT ' + name + ': ' + str(len(environment_lines)) + ' baseline diagnostics retained in logs', flush=True)
            print(('PASS' if result.returncode == 0 and not failed else 'FAIL') + ' ' + name, flush=True)
            for line in result.stdout.splitlines():
                if re.search(r'RESULT|SUMMARY|BLOCKED|FAIL ', line):
                    print(line, flush=True)
            if failed:
                return 1
        return result.returncode

    if args.mode == 'test':
        cases = [('import', ['--headless', '--editor', '--import', '--quit'])]
        # Hitstop checks use real elapsed time. Fast fixed-step execution would
        # advance their simulation watchdog while the wall clock is waiting.
        cases += [(name, ['--headless', *([] if name == 'combat_impact' else ['--fixed-fps', '60']), '--script', 'res://tests/' + script + '.gd',
                         *(['--', '--output=' + (output / name).as_posix()] if name in ('dungeon_creature', 'dungeon_camera', 'dungeon_ink') else [])]) for name, script in CHECKS]
        cases += [('settings', ['--headless', '--fixed-fps', '60', 'res://tests/slime_settings_test.tscn'])]
        exit_code = 0
        for name, command_args in cases:
            code = run(name, command_args, checked=True)
            if name == 'import' and code:
                return code
            if code:
                exit_code = code
        return exit_code
    if args.mode in ('capture', 'dungeon_capture'):
        return run('dungeon-native', ['--resolution', '1280x720', '--fixed-fps', '60', '--script', 'res://tests/dungeon_route_test.gd', '--', '--capture'], checked=True)
    return run(args.mode, ['--editor'] if args.mode == 'editor' else [])


if __name__ == '__main__':
    raise SystemExit(main())
