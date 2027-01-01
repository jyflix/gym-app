#!/usr/bin/env python3
"""Walks through the finished app on a connected phone or an emulator.

    flutter build apk --release
    python3 tool/try_on_android.py build/app/outputs/flutter-apk/app-release.apk

It finds everything by the words a screen reader would say, and stops at the
first thing that is missing. Pictures of each step go to build/phone/.

Give it a walk of your own: what to tap, one after the other.

    python3 tool/try_on_android.py app.apk Explore 'Step in' '^Fuel$' 'Add '
"""

import html
import pathlib
import re
import subprocess
import sys
import time

APP = 'club.knurl.app'
PICTURES = pathlib.Path('build/phone')
LOG = PICTURES / 'log.txt'


def adb(*args, binary=False):
    try:
        done = subprocess.run(['adb', *args], capture_output=True, timeout=90)
    except subprocess.TimeoutExpired:
        print(f'\nFAILED: the phone stopped answering.\n\n{log(60)}')
        sys.exit(1)
    return done.stdout if binary else done.stdout.decode(errors='replace')


def stop(why):
    print(f'\nFAILED: {why}\n\n{log(60)}')
    picture('stopped here')
    sys.exit(1)


def log(last):
    """What the phone said about the app."""
    words = r'flutter|impeller|AndroidRuntime|FATAL|libc |DEBUG |lowmemory|' + APP
    lines = LOG.read_text(errors='replace').splitlines() if LOG.exists() else []
    return '\n'.join([li for li in lines if re.search(words, li)][-last:])


def nodes():
    """Everything with words on the screen: the words and where they are."""
    raw = ''
    for _ in range(8):
        adb('shell', 'uiautomator', 'dump', '/sdcard/knurl.xml')
        raw = adb('exec-out', 'cat', '/sdcard/knurl.xml')
        if APP in raw:
            break
        time.sleep(1)
    found = []
    for node in re.findall(r'<node [^>]*>', raw):
        has = dict(re.findall(r'([\w-]+)="([^"]*)"', node))
        words = html.unescape(has.get('content-desc') or has.get('text') or '')
        box = [int(n) for n in re.findall(r'-?\d+', has.get('bounds', ''))]
        if words and len(box) == 4 and box[2] > box[0] and box[3] > box[1]:
            found.append((words.replace('\n', ', '), box))
    return found


def see(pattern, seconds=40):
    """Waits until something on the screen matches, and says where it is."""
    end = time.time() + seconds
    while True:
        on = nodes()
        for words, box in on:
            if re.search(pattern, words):
                print(f'  sees "{words[:70]}"')
                return box
        if time.time() > end:
            stop(f'nothing says "{pattern}". There is: {[w for w, _ in on]}')
        time.sleep(0.5)


def press(box):
    left, top, right, bottom = box
    at = str((left + right) // 2), str((top + bottom) // 2)
    adb('shell', 'input', 'tap', *at)


def tap(pattern):
    press(see(pattern))
    time.sleep(1.5)


def slide(pattern):
    """Pulls the plate of a slider from one end to the other."""
    left, top, right, bottom = see(pattern)
    y = str((top + bottom) // 2)
    thumb = (bottom - top) // 2
    adb('shell', 'input', 'swipe', str(left + thumb), y, str(right - 8), y, '700')
    time.sleep(2)


def step_in(name):
    """Changes role: pushes the plates on the profile along until this person's is
    there, and taps it."""
    tap('Your profile and settings')
    see('Step into another role')
    for _ in range(4):
        plates = [(w, box) for w, box in nodes() if w.startswith('Step in as')]
        if any(w.startswith(f'Step in as {name}') for w, _ in plates):
            break
        if plates:
            _, top, _, bottom = plates[0][1]
            y = str((top + bottom) // 2)
            adb('shell', 'input', 'swipe', '900', y, '250', y, '400')
        time.sleep(1.5)
    tap(f'Step in as {name}')
    see('Your profile and settings')
    time.sleep(2)


def picture(name):
    PICTURES.mkdir(parents=True, exist_ok=True)
    count = len(list(PICTURES.glob('*.png'))) + 1
    path = PICTURES / f'{count:02}_{name.replace(" ", "_")}.png'
    shot = adb('exec-out', 'screencap', '-p', binary=True)
    if shot.startswith(b'\x89PNG'):
        path.write_bytes(shot)


def start():
    """Opens the app the way a tap on its icon does."""
    out = adb('shell', 'am', 'start', '-W', '-n', f'{APP}/.MainActivity')
    took = re.search(r'TotalTime: (\d+)', out)
    print(f'  started in {took[1] if took else "?"} ms')


def own_walk(*steps):
    start()
    for step in steps:
        tap(step)
        time.sleep(1.5)
        if not nodes():
            stop(f'the app is gone after "{step}"')
        picture(re.sub(r'\W+', ' ', step).strip().lower())


def long_walk():
    print('A first start')
    start()
    see('Get a grip')
    picture('welcome')
    tap('Explore with a demo account')
    see('Pick your plate')
    picture('pick a plate')

    print('The member')
    tap('Step in as Aarav')
    see('Your profile and settings')
    time.sleep(3)
    picture('member today')
    for tab, sign in [
        ('Train', 'Last 7 days'),
        ('Classes', 'Mine'),
        ('Fuel', 'kcal'),
        ('You', 'Training days'),
    ]:
        tap(f'^{tab}$')
        see(sign)
        picture(f'member {tab.lower()}')

    print('A workout')
    tap('^Train$')
    tap('^Start ')
    tap('^Done$')
    see('Skip rest')
    picture('member rest')

    print('Killed and opened again')
    time.sleep(2)
    adb('shell', 'am', 'force-stop', APP)
    start()
    see('Your profile and settings')
    see('^Continue ')
    picture('member after a restart')

    for who, tabs in [
        ('Dev', ['Members', 'Sign-ups', 'Till', 'Lockers', 'Gate']),
        ('Meera', ['Clients', 'Plans', 'Classes', 'Inbox']),
        ('Ananya', ['Clients', 'Foods', 'Inbox']),
        ('Ravi', ['Machines', 'Round', 'Map']),
        ('Farah', ['People', 'Money', 'Classes', 'Control']),
        ('Zoya', ['Tour', 'Classes', 'Plans']),
    ]:
        print(f'Stepping in as {who}')
        step_in(who)
        picture(who)
        for tab in tabs:
            # A badge adds how many are new: "Inbox, 2 new".
            tap(f'^{tab}(,|$)')
            picture(f'{who} {tab}')
        if who == 'Dev':
            tap('Scan a pass')
            see('Hold a pass in the frame')
            time.sleep(2)
            picture('Dev scans a pass')
            adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
            time.sleep(1)


def main(apk, *walk):
    adb('wait-for-device')
    adb('uninstall', APP)
    # -g gives it the camera, so that nobody has to answer the question.
    print(adb('install', '-r', '-g', apk).strip())
    adb('logcat', '-c')
    LOG.parent.mkdir(parents=True, exist_ok=True)
    listening = subprocess.Popen(['adb', 'logcat', '-v', 'time'], stdout=LOG.open('wb'))

    own_walk(*walk) if walk else long_walk()

    listening.terminate()
    said = log(40)
    if 'FATAL' in said or 'Unhandled' in said:
        stop('the app reported an error')
    print(f'\nEverything was there. The last the phone said about it:\n{said}')


if __name__ == '__main__':
    main(*sys.argv[1:])
