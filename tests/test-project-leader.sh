#!/usr/bin/env bash
# 管理CLIの内部不変条件。HOME・必読・宣言・通知・Codexをすべてfixtureへ隔離する。
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 - "$ROOT" <<'PY'
import csv
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

repo = Path(sys.argv[1])
cli = repo / 'team/connect/codex/project-leader.py'
passed = 0

with tempfile.TemporaryDirectory(prefix='project-leader-test-') as temporary:
    root = Path(temporary)
    home, binary, prefs = root / 'home', root / 'bin', root / 'prefs'
    worktree = root / 'worktree'
    project, state = root / 'project', root / 'project/output/team'
    for directory in (home, binary, prefs, worktree, project / 'docs', project / 'work', project / 'output'):
        directory.mkdir(parents=True, exist_ok=True)
    note = root / 'vault/Projects/example.md'
    note.parent.mkdir(parents=True)
    note.write_text('## 目的\nfixture\n## Tasks\n')
    notes = 'absolute-rules core-conduct core-workflow coding-delegation worker-role-prompts vault-operation codex-exec-worker session-handoff project-tasks-format'.split()
    for name in notes:
        (prefs / (name + '.md')).write_text('fixture ' + name)
    (binary / 'cmux').write_text('''#!/bin/sh
if [ "$1" = read-screen ]; then exit 0; fi
if [ "$1" = notify ]; then printf '%s\\n' "$3" >> "$HOME/notices"; exit 0; fi
exit 9
''')
    (binary / 'osascript').write_text('#!/bin/sh\nexit 0\n')
    (binary / 'launchctl').write_text('#!/bin/sh\nexit 0\n')
    (binary / 'codex').write_text('''#!/usr/bin/env python3
import json, os, pathlib, subprocess, sys, time
root = pathlib.Path(os.environ['LEADER_TEST_ROOT'])
prompt = sys.stdin.read()
# This fixture task writes state and its Projects note outside -C. Reject
# restricted modes instead of silently pretending those writes were allowed.
if sys.argv[sys.argv.index('-s') + 1] != 'danger-full-access':
    print('fixture: external record/note writes denied by sandbox', file=sys.stderr)
    sys.exit(13)
with (root / 'calls.jsonl').open('a') as stream:
    stream.write(json.dumps({'argv':sys.argv[1:], 'prompt':prompt,
        'worker':os.environ.get('AIENV_CODEX_WORKER'),
        'leader':os.environ.get('AIENV_CODEX_PROJECT_LEADER')}) + '\\n')
print(json.dumps({'type':'thread.started', 'thread_id':'fixture-thread'}), flush=True)
while (root / 'wait').exists():
    time.sleep(.05)
state = pathlib.Path(os.environ['LEADER_TEST_STATE'])
note = pathlib.Path(os.environ['LEADER_TEST_NOTE'])
note.write_text(note.read_text() + '\\nfixture parent update')
command = [sys.executable, os.environ['LEADER_TEST_CLI']]
report = root / 'report.json'
report.write_text(json.dumps({'summary':'fixture summary','pending':['approval'],
    'reason':'fixture boundary','read_notes':['fixture'],'written_notes':[]}))
subprocess.run(command + ['report','--state-dir',str(state),'--file',str(report)], check=True, stdout=subprocess.DEVNULL)
subprocess.run(command + ['report','--state-dir',str(state),'--file',str(report)], check=True, stdout=subprocess.DEVNULL)
notices = pathlib.Path(os.environ['HOME']) / 'notices'
(root / 'before-exit-notices').write_text(str(len(notices.read_text().splitlines()) if notices.exists() else 0))
if (root / 'recover-ok').exists():
    event = root / 'recovered.json'
    event.write_text(json.dumps({'actor':'parent','worker':'parent','event':'recovery-complete',
        'execution':'ended','work':'stopped','ref':'fixture-stop-and-diff-check'}))
    subprocess.run(command + ['event','--state-dir',str(state),'--file',str(event)], check=True, stdout=subprocess.DEVNULL)
pathlib.Path(sys.argv[sys.argv.index('-o')+1]).write_text('fixture final report')
sys.exit(3 if (root / 'error').exists() else 0)
''')
    for path in binary.iterdir():
        path.chmod(0o755)
    declaration = root / 'declarations.json'
    declaration.write_text(json.dumps({'version':1,'workspaces':{'fixture-workspace':'example'}}))
    env = dict(os.environ, HOME=str(home), PATH=str(binary) + os.pathsep + os.environ['PATH'],
               AIENV_PREFERENCES_DIR=str(prefs), CMUX_TASK_STATE=str(declaration),
               CMUX_TASK_CMUX_BIN=str(binary / 'cmux'), AIENV_NOTIFY_WAIT_SECS='1',
               LEADER_TEST_ROOT=str(root), LEADER_TEST_STATE=str(state), LEADER_TEST_CLI=str(cli),
               LEADER_TEST_NOTE=str(note))
    # Never inherit selected components, a real ledger, or a real notification log.
    for key in ('AIENV_LEDGER','AIENV_COMPONENTS_FILE','AIENV_NOTIFY_LOG','CMUX_SOCKET_PATH',
                'CMUX_BUNDLED_CLI_PATH','CMUX_WORKSPACE_ID','CMUX_SURFACE_ID'):
        env.pop(key, None)
    # The production ledger has no destinations (2026-11-20); check delivery through a routed copy.
    rows = [line.split('\t') for line in (repo / 'core/data/ledger.tsv').read_text().splitlines()]
    for row in rows:
        if row[0] == 'part' and row[2:5] == ['notify', 'connect', 'cmux']:
            row[7] = 'call.ask'
    routed = root / 'routed.tsv'
    routed.write_text(''.join('\t'.join(row) + '\n' for row in rows))
    env['AIENV_LEDGER'] = str(routed)

    def invoke(command, *args, ok=True):
        result = subprocess.run([sys.executable,str(cli),command,'--state-dir',str(state),*map(str,args)],
                                env=env, capture_output=True, text=True)
        assert (result.returncode == 0) == ok, result.stderr
        return json.loads(result.stdout) if ok else result

    def check(label):
        global passed
        passed += 1
        print('ok - ' + label)

    def settle():
        # Bounded waits on fixture processes only; the production manager never polls workers.
        deadline = time.monotonic() + 12
        while time.monotonic() < deadline:
            result = invoke('status')
            if result['status'] != 'running':
                return result
            time.sleep(.1)
        raise AssertionError('fixture execution did not finish')

    def data(command, value):
        path = root / (command + '.json')
        path.write_text(json.dumps(value))
        return invoke(command, '--file', path)

    parent_env = dict(env, AIENV_CODEX_WORKER='0', AIENV_CODEX_PROJECT_LEADER='1')
    hook = subprocess.run(['bash', str(repo / 'team/connect/codex/session-start-read.sh')],
                          env=parent_env, capture_output=True, text=True, check=True)
    context = json.loads(hook.stdout)['hookSpecificOutput']['additionalContext']
    assert '親の必読' in context and '外部脳ヘルス' not in context and '不足' not in context
    worker_hook = subprocess.run(['bash', str(repo / 'team/connect/codex/session-start-read.sh')],
                                 env=dict(parent_env, AIENV_CODEX_WORKER='1'),
                                 capture_output=True, text=True, check=True)
    assert json.loads(worker_hook.stdout)['hookSpecificOutput']['additionalContext'] == ''
    check('parent SessionStart does not run the Mac leader bootstrap')

    usage, prompt = root / 'usage.md', root / 'request.md'
    usage.write_text('fixture usage checked; above stop point')
    prompt.write_text('fixture request')
    init_args = ['--project','example','--project-dir',project,'--cwd',worktree,'--note',note,
                 '--goal','fixture goal','--source','fixture input reference','--workspace','fixture-workspace',
                 '--surface','fixture-surface','--candidate','fixture-candidate','--model','fixture-model',
                 '--effort','high','--selection-ref',usage,'--sandbox','danger-full-access']
    # Registration cannot bypass the existing note/declaration prerequisites.
    note.unlink()
    invoke('init', *init_args, ok=False)
    assert not state.exists()
    note.write_text('## Tasks\n')
    invoke('init', *init_args)
    assert invoke('status')['status'] == 'not-started'
    check('registration preserves the note-before-parent boundary')

    for sandbox in ('read-only', 'workspace-write'):
        denied = subprocess.run([str(binary / 'codex'), 'exec', '-s', sandbox],
                                input='fixture request', env=env, capture_output=True, text=True)
        assert denied.returncode == 13 and 'writes denied' in denied.stderr
    assert not (root / 'calls.jsonl').exists()
    check('fake Codex detects restricted modes before writing external state or notes')

    assignment = dict(id='a1',stage='implementation',scope='fixture scope',artifact='fixture artifact',
                      role='implementer',worker='fixture-worker',address='fixture-address',parent_thread='fixture-thread',
                      candidate='fixture-candidate',model='fixture-model',effort='high',selection_ref='fixture usage')
    data('assign', assignment)
    data('assign', dict(assignment,id='a2',worker='replacement-worker',replaces='a1',handoff_ref='fixture-handoff'))
    event = dict(actor='parent',worker='fixture-worker',event='consult',execution='ended',
                 work='consultation-wait',peer='replacement-worker',ref='fixture consultation')
    data('event', event)
    rows = list(csv.DictReader((state / 'assignments.tsv').open(),delimiter='\t'))
    assert len(rows) == 2 and rows[1]['replaces'] == 'a1'
    assert invoke('status')['current_assignment_ids'] == ['a2']
    assert json.loads((state / 'latest.json').read_text())['workers']['fixture-worker']['work'] == 'consultation-wait'
    assert json.loads((state / 'events.jsonl').read_text())['execution'] == 'ended'
    check('assignment history and explicit execution/work states stay distinct')

    try:
        (root / 'wait').touch()
        invoke('start','--prompt-file',prompt,'--usage-ref',usage)
        assert invoke('status')['status'] == 'running'
        invoke('resume','--prompt-file',prompt,'--usage-ref',usage,ok=False)
        invoke('collect',ok=False)
    finally:
        (root / 'wait').unlink(missing_ok=True)
    result = settle()
    assert result['status'] == 'finished' and result['exit'] == 0
    assert invoke('collect')['final_report'] == 'fixture final report'
    call = json.loads((root / 'calls.jsonl').read_text().splitlines()[0])
    assert call['worker'] == '0' and call['leader'] == '1'
    assert all(str(prefs / (name + '.md')) in call['prompt'] for name in notes)
    assert 'core-worker.md' not in call['prompt'] and 'worker-role-implementer.md' not in call['prompt']
    assert '本人承認前' in call['prompt']
    assert '同じ報告で通知口を別途呼ばない' in call['prompt']
    assert call['argv'][call['argv'].index('-s')+1] == 'danger-full-access'
    assert call['argv'][call['argv'].index('-C')+1] == str(worktree.resolve())
    assert 'fixture parent update' in note.read_text()
    assert '📣 example' in (home / 'notices').read_text()
    check('detached run refuses a duplicate and collects EXIT plus report after notification')
    assert (root / 'before-exit-notices').read_text() == '1'
    assert len((home / 'notices').read_text().splitlines()) == 1
    check('parent report notifies once before exit, including repeated report saves')

    # A changed display only changes the mapping, never starts another Codex process.
    before = (root / 'calls.jsonl').read_text()
    invoke('display','--workspace','fixture-workspace','--surface','replacement-surface')
    output = subprocess.run([sys.executable,str(cli),'view','--state-dir',str(state)],env=env,capture_output=True,text=True)
    assert 'fixture final report' in output.stdout and output.returncode == 0
    assert (root / 'calls.jsonl').read_text() == before
    invoke('resume','--prompt-file',prompt,'--usage-ref',usage)
    assert settle()['status'] == 'finished'
    call = json.loads((root / 'calls.jsonl').read_text().splitlines()[-1])
    assert call['argv'][-4:] == ['resume','--','fixture-thread','-']
    assert call['argv'][call['argv'].index('-m')+1] == 'fixture-model'
    assert 'model_reasoning_effort=high' in call['argv']
    check('display restoration is read-only; resume keeps the saved thread and model')

    # Nonzero exit, then one failed recovery: no normal resume or second recovery.
    (root / 'error').touch()
    invoke('resume','--prompt-file',prompt,'--usage-ref',usage)
    result = settle()
    assert result['status'] == 'unconfirmed' and result['worker_records_status'] == 'unconfirmed'
    assert result['last_recorded']['fixture-worker']['work'] == 'consultation-wait'
    invoke('resume','--prompt-file',prompt,'--usage-ref',usage,ok=False)
    invoke('recover','--prompt-file',prompt,'--usage-ref',usage)
    assert settle()['status'] == 'unconfirmed'
    invoke('recover','--prompt-file',prompt,'--usage-ref',usage,ok=False)
    check('failed recovery stays unconfirmed and cannot be retried')

    # Reconstruct an abandoned run without EXIT; no process or child state is invented.
    metadata = json.loads((state / 'project.json').read_text())
    directory = state / 'runs' / metadata['run']
    (directory / 'wrapper.log').write_text('THREAD_ID:fixture-thread\n')
    metadata.update(recovery_attempted=False,recovery_complete=False)
    (state / 'project.json').write_text(json.dumps(metadata))
    (root / 'error').unlink()
    assert invoke('status')['status'] == 'unconfirmed'
    (root / 'recover-ok').touch()
    invoke('recover','--prompt-file',prompt,'--usage-ref',usage)
    assert settle()['status'] == 'finished'
    assert '新しい制作は始めない' in json.loads((root / 'calls.jsonl').read_text().splitlines()[-1])['prompt']
    check('missing EXIT needs explicit recovery completion before collection')

    # Notification failure leaves the saved report collectable on the next turn.
    (root / 'recover-ok').unlink()
    (binary / 'cmux').write_text('#!/bin/sh\n[ "$1" = read-screen ] && exit 0\nexit 1\n')
    no_dest = root / 'no-dest.tsv'
    no_dest.write_text('\n'.join(line for line in (repo / 'core/data/ledger.tsv').read_text().splitlines()
                                 if not (line.startswith('part\t') and '\tnotify\tconnect\t' in line)) + '\n')
    env['AIENV_LEDGER'] = str(no_dest)
    invoke('resume','--prompt-file',prompt,'--usage-ref',usage)
    assert settle()['notification'] == 'unknown'
    assert invoke('collect')['report']['pending'] == ['approval']
    check('notification failure cannot lose the saved decision wait')

    # A PID reused by another process must not make an old execution appear live.
    metadata = json.loads((state / 'project.json').read_text())
    (state / 'runs' / metadata['run'] / 'runner.pid').write_text(f'{os.getpid()}\nobsolete process start\n')
    assert invoke('status')['status'] == 'finished'
    check('retained execution records distinguish a reused PID by its start time')

    denied = invoke('recover-confirm', ok=False)
    assert 'requires an attempted recover run' in denied.stderr
    check('recover-confirm refuses a normal finished run')

    # Independent history: quota failure followed by a successful process exit,
    # but no recovery-complete. Existing cases above retain their original state.
    state = project / 'output/recovery-team'
    env['LEADER_TEST_STATE'] = str(state)
    invoke('init', *init_args)
    data('assign', assignment)
    data('assign', dict(assignment, id='old', worker='replaced-worker'))
    data('assign', dict(assignment, id='ended', worker='ended-worker', replaces='old',
                        handoff_ref='fixture-handoff'))
    data('assign', dict(assignment, id='unknown', worker='unknown-worker'))
    for worker, execution in (('fixture-worker', 'running'), ('replaced-worker', 'running'),
                              ('ended-worker', 'ended'), ('unknown-worker', 'unknown')):
        data('event', dict(event, worker=worker, execution=execution))
    before_workers = json.loads((state / 'latest.json').read_text())['workers']
    (root / 'error').touch()
    invoke('start', '--prompt-file', prompt, '--usage-ref', usage)
    assert settle()['status'] == 'unconfirmed'
    denied = invoke('resume', '--prompt-file', prompt, '--usage-ref', usage, ok=False)
    assert 'run recover before new work' in denied.stderr and 'recover-confirm' not in denied.stderr
    (root / 'error').unlink()
    invoke('recover', '--prompt-file', prompt, '--usage-ref', usage)
    result = settle()
    assert result['status'] == 'unconfirmed' and result['exit'] == 0
    for command in ('resume', 'recover'):
        denied = invoke(command, '--prompt-file', prompt, '--usage-ref', usage, ok=False)
        assert 'recover-confirm' in denied.stderr and 'recovery-complete with evidence' in denied.stderr
    recovery_prompt = json.loads((root / 'calls.jsonl').read_text().splitlines()[-1])['prompt']
    assert all(text in recovery_prompt for text in ('worker-prepare', '繰り返さず', '現物・差分', 'recover-confirm'))
    check('unfinished recovery guides resume and repeated recover to parent confirmation')

    # The CLI resolves --state-dir (macOS temp paths gain /private).
    evidence = state.resolve() / 'recovery' / f"confirm-run{result['run']}.json"
    before_events = (state / 'events.jsonl').read_bytes()
    started = subprocess.run(['ps', '-p', str(os.getpid()), '-o', 'lstart='],
                             env=dict(env, LC_ALL='C'), capture_output=True, text=True,
                             check=True).stdout.strip()
    old_run = state / 'runs/1'
    # Each stored PID source in a previous run must block confirmation too.
    for source in ('runner_pid', 'wrapper_pid', 'runner.pid', 'codex.pid'):
        path = old_run / ('run.json' if source.endswith('_pid') else source)
        original = path.read_bytes()
        try:
            if source.endswith('_pid'):
                value = json.loads(original)
                value.update({source: os.getpid(), source.replace('_pid', '_started'): started})
                path.write_text(json.dumps(value))
            else:
                path.write_text(f'{os.getpid()}\n{started}\n')
            denied = invoke('recover-confirm', ok=False)
            assert 'still alive' in denied.stderr and str(os.getpid()) in denied.stderr
            assert str(path) in denied.stderr
            assert (state / 'events.jsonl').read_bytes() == before_events and not evidence.exists()
        finally:
            path.write_bytes(original)
    path = old_run / 'runner.pid'
    original = path.read_bytes()
    try:
        path.write_text(f'{os.getpid()}\n')
        denied = invoke('recover-confirm', ok=False)
        assert 'still alive' in denied.stderr and str(os.getpid()) in denied.stderr
    finally:
        path.write_bytes(original)
    denied = invoke('recover-confirm', '--reason', 'unsupported-reason', ok=False)
    assert 'invalid unavailable reason' in denied.stderr
    assert (state / 'events.jsonl').read_bytes() == before_events and not evidence.exists()
    check('recover-confirm rejects live historical PIDs, missing start times and invalid reasons without events')

    confirmed = invoke('recover-confirm', '--reason', 'quota-exhausted')
    assert confirmed['evidence'] == str(evidence) and evidence.is_file()
    proof = json.loads(evidence.read_text())
    assert proof['reason'] == 'quota-exhausted' and proof['checked_at']
    assert confirmed['checked_pid_count'] == len({item['pid'] for item in proof['processes']}) > 0
    assert all(not item['alive'] and item['sources'] for item in proof['processes'])
    assert {Path(source.split('#')[0]).parent.name for item in proof['processes']
            for source in item['sources']} == {'1', '2'}
    targets = [dict(assignment='a1', worker='fixture-worker'), dict(assignment='unknown', worker='unknown-worker')]
    assert confirmed['recorded_workers'] == proof['targets'] == targets
    latest = json.loads((state / 'latest.json').read_text())['workers']
    for target in targets:
        record = latest[target['worker']]
        assert record['event'] == 'worker-unavailable' and record['assignment'] == target['assignment']
        assert (record['execution'], record['work'], record['reason'], record['ref']) == (
            'ended', 'unconfirmed', 'quota-exhausted', str(evidence))
    for worker in ('replaced-worker', 'ended-worker'):
        assert latest[worker] == before_workers[worker]
    history = [json.loads(line) for line in (state / 'events.jsonl').read_text().splitlines()]
    assert len(history) == len(before_events.splitlines()) + len(targets) + 1
    assert history[-1] == latest['parent']
    assert (history[-1]['event'], history[-1]['execution'], history[-1]['work'], history[-1]['ref']) == (
        'recovery-complete', 'ended', 'parent-wait', str(evidence))
    assert invoke('status')['status'] == 'finished'
    assert 'incomplete recovery' in invoke('recover-confirm', ok=False).stderr
    invoke('resume', '--prompt-file', prompt, '--usage-ref', usage)
    assert settle()['status'] == 'finished'
    check('parent confirmation records evidence and current unavailable workers, then permits resume')

print(f'PASS={passed} FAIL=0')
PY
