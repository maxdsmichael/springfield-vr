"""Desktop launcher for building Springfield VR from a local PS3 folder or ZIP."""
import json
import os
import queue
import subprocess
import sys
import threading
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, ttk
from tkinter.scrolledtext import ScrolledText

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'tools'))
from config import load_local
from setup import guess

ROOM_LABELS = {
    'tv-room': 'TV room', 'lisas-room': "Lisa’s room", 'barts-room': "Bart’s room",
    'maggies-room': "Maggie’s room", 'parents-bedroom': 'Main bedroom',
    'parents-bathroom': 'Main bathroom', 'bathroom': 'Kids’ bathroom', 'gym': 'Practice room',
}


class Builder:
    def __init__(self, window):
        self.window = window
        window.title('Springfield VR · Build house')
        banner = tk.Frame(window, bg='#243452', padx=20, pady=14)
        banner.pack(fill='x')
        tk.Label(banner, text='Springfield VR', font=('TkDefaultFont', 17, 'bold'),
                 bg='#243452', fg='#ffdd70').pack(anchor='w')
        tk.Label(banner, text='Build the house on this computer. Export your Quest APK separately in Godot.',
                 bg='#243452', fg='white').pack(anchor='w')
        frame = ttk.Frame(window, padding=(20, 16))
        frame.pack(fill='both', expand=True)
        frame.columnconfigure(1, weight=1)
        frame.rowconfigure(9, weight=1)
        settings = load_local()
        self.source = tk.StringVar(value=settings.get('game_source', ''))
        self.blender = tk.StringVar(value=settings.get('blender') or guess('blender', ['blender']))
        self.godot = tk.StringVar(value=settings.get('godot') or guess('godot', ['godot', 'godot4']))
        self.status = tk.StringVar(value='The first build downloads two XR add-ons. Your game files stay local.')
        self.messages = queue.Queue()
        self.running = False
        self.inputs = []
        house = json.loads((ROOT / 'house.json').read_text(encoding='utf-8'))
        self.rooms = house['rooms'] + [house['gym']['room']]

        def row(i, label, variable, pickers):
            ttk.Label(frame, text=label).grid(row=i, column=0, sticky='w', padx=(0, 14))
            entry = ttk.Entry(frame, textvariable=variable, width=50)
            entry.grid(row=i, column=1, columnspan=3 - len(pickers), sticky='ew', pady=5)
            self.inputs.append(entry)
            for col, (title, picker) in enumerate(pickers, 4 - len(pickers)):
                def choose(var=variable, get_path=picker):
                    path = get_path()
                    if path:
                        var.set(path)
                button = ttk.Button(frame, text=title, command=choose)
                button.grid(row=i, column=col, padx=(6, 0))
                self.inputs.append(button)

        ttk.Label(frame, text='Choose the folder or ZIP containing your PS3 copy of The Simpsons Game (2007).').grid(
            row=0, column=0, columnspan=4, sticky='w', pady=(0, 6))
        row(1, 'PS3 game', self.source, [
            ('Folder…', lambda: filedialog.askdirectory(title='Select your PS3 game folder')),
            ('ZIP…', lambda: filedialog.askopenfilename(title='Select your PS3 game ZIP',
                                                       filetypes=[('ZIP archive', '*.zip')]))])
        row(2, 'Blender 4.2+', self.blender, [('Browse…', lambda: filedialog.askopenfilename(title='Select Blender'))])
        row(3, 'Godot 4.7', self.godot, [('Browse…', lambda: filedialog.askopenfilename(title='Select Godot'))])
        ttk.Label(frame, text='Godot is optional for building the rooms. You need it to play or export.').grid(
            row=4, column=1, columnspan=3, sticky='w', pady=(0, 12))
        ttk.Separator(frame).grid(row=5, column=0, columnspan=4, sticky='ew')
        ttk.Label(frame, textvariable=self.status, wraplength=610).grid(
            row=6, column=0, columnspan=4, sticky='w', pady=(12, 6))
        self.progress = ttk.Progressbar(frame, maximum=len(self.rooms) + 1)
        self.progress.grid(row=7, column=0, columnspan=4, sticky='ew')
        self.details = ttk.Button(frame, text='Show build log', command=self.toggle_log)
        self.details.grid(row=8, column=0, columnspan=2, sticky='w', pady=(12, 0))
        self.button = ttk.Button(frame, text='Build house', command=self.start, padding=(18, 5))
        self.button.grid(row=8, column=2, columnspan=2, sticky='e', pady=(12, 0))
        self.log = ScrolledText(frame, height=10, width=70, state='disabled')
        self.log.grid(row=9, column=0, columnspan=4, sticky='nsew', pady=(12, 0))
        self.log.grid_remove()
        window.protocol('WM_DELETE_WINDOW', self.close)

    def toggle_log(self):
        if self.log.grid_info():
            self.log.grid_remove()
            self.details.configure(text='Show build log')
        else:
            self.log.grid()
            self.log.see('end')
            self.details.configure(text='Hide build log')

    def update_progress(self, line):
        if line.startswith('downloading '):
            self.status.set('Downloading the XR add-ons…')
        elif line.startswith('Importing '):
            if line == 'Importing rooms into Godot.':
                self.progress['value'] = len(self.rooms)
            self.status.set(line)
        elif line.startswith('building '):
            room = line.removeprefix('building ')
            if room in self.rooms:
                index = self.rooms.index(room)
                self.progress['value'] = index
                label = ROOM_LABELS.get(room, room.replace('-', ' ').capitalize())
                self.status.set(f'Building {index + 1} of {len(self.rooms)}  ·  {label}')

    def start(self):
        if self.running:
            return
        path = self.source.get().strip()
        if not path:
            self.status.set('Choose your game folder or ZIP first.')
            return
        blender = self.blender.get().strip()
        if not blender:
            self.status.set('Choose the Blender executable with Browse… first.')
            return
        command = [sys.executable, '-u', str(ROOT / 'tools/setup.py'), '--build-house', path,
                   '--blender', blender, '--godot', self.godot.get().strip()]
        self.running = True
        for widget in [self.button, *self.inputs]:
            widget.state(['disabled'])
        self.status.set('Checking the game files and tools…')
        self.progress['value'] = 0
        self.log.configure(state='normal')
        self.log.delete('1.0', 'end')
        self.log.configure(state='disabled')
        threading.Thread(target=self.run, args=(command,), daemon=True).start()
        self.window.after(100, self.poll)

    def run(self, command):
        try:
            with subprocess.Popen(command, cwd=ROOT, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace',
                                  env={**os.environ, 'PYTHONIOENCODING': 'utf-8'},
                                  creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0)) as process:
                for line in process.stdout:
                    self.messages.put(line)
                self.messages.put(process.wait())
        except OSError as exc:
            self.messages.put(str(exc) + '\n')
            self.messages.put(1)

    def poll(self):
        self.log.configure(state='normal')
        while not self.messages.empty():
            item = self.messages.get_nowait()
            if isinstance(item, int):
                self.running = False
                for widget in [self.button, *self.inputs]:
                    widget.state(['!disabled'])
                if item == 0:
                    self.progress['value'] = self.progress['maximum']
                    self.status.set('House built. Open godot/project.godot in Godot 4.7.\n'
                                    'For Quest, choose Project → Install Android Build Template… then Export → Quest.')
                else:
                    self.status.set('Build stopped. Check the last message in the log and try again.')
                    if not self.log.grid_info():
                        self.toggle_log()
                break
            self.update_progress(item.rstrip())
            self.log.insert('end', item)
            self.log.see('end')
        self.log.configure(state='disabled')
        if self.running:
            self.window.after(100, self.poll)

    def close(self):
        if self.running:
            self.status.set('The build is still running. Keep this window open to see the result.')
        else:
            self.window.destroy()


if __name__ == '__main__':
    root = tk.Tk()
    Builder(root)
    root.mainloop()
