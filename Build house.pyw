"""Desktop launcher for building Springfield VR from a local PS3 folder or ZIP."""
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


class Builder:
    def __init__(self, window):
        self.window = window
        window.title('Springfield VR · Build house')
        frame = ttk.Frame(window, padding=16)
        frame.pack(fill='both', expand=True)
        frame.columnconfigure(1, weight=1)
        frame.rowconfigure(5, weight=1)
        settings = load_local()
        self.source = tk.StringVar(value=settings.get('game_source', ''))
        self.blender = tk.StringVar(value=settings.get('blender') or guess('blender', ['blender']))
        self.godot = tk.StringVar(value=settings.get('godot') or guess('godot', ['godot', 'godot4']))
        self.status = tk.StringVar(value='Choose your copy of The Simpsons Game for PS3.')
        self.messages = queue.Queue()
        self.running = False

        def row(i, label, variable, pickers):
            ttk.Label(frame, text=label).grid(row=i, column=0, sticky='w', padx=(0, 8))
            ttk.Entry(frame, textvariable=variable, width=44).grid(row=i, column=1, sticky='ew', pady=4)
            for col, (title, picker) in enumerate(pickers, 2):
                def choose(var=variable, get_path=picker):
                    path = get_path()
                    if path:
                        var.set(path)
                ttk.Button(frame, text=title, command=choose).grid(row=i, column=col, padx=(4, 0))

        row(0, 'PS3 game', self.source, [
            ('Folder…', lambda: filedialog.askdirectory(title='Select your PS3 game folder')),
            ('ZIP…', lambda: filedialog.askopenfilename(title='Select your PS3 game ZIP',
                                                       filetypes=[('ZIP archive', '*.zip')]))])
        row(1, 'Blender', self.blender, [('Browse…', lambda: filedialog.askopenfilename(title='Select Blender'))])
        row(2, 'Godot (optional)', self.godot, [('Browse…', lambda: filedialog.askopenfilename(title='Select Godot'))])
        self.button = ttk.Button(frame, text='Build house', command=self.start)
        self.button.grid(row=3, column=0, sticky='w', pady=10)
        ttk.Label(frame, textvariable=self.status, wraplength=480).grid(row=3, column=1, columnspan=3, sticky='w')
        self.log = ScrolledText(frame, height=15, width=75, state='disabled')
        self.log.grid(row=5, column=0, columnspan=4, sticky='nsew')
        window.protocol('WM_DELETE_WINDOW', self.close)

    def start(self):
        if self.running:
            return
        path = self.source.get().strip()
        if not path:
            self.status.set('Choose your game folder or ZIP first.')
            return
        command = [sys.executable, '-u', str(ROOT / 'tools/setup.py'), '--build-house', path]
        for flag, value in [('--blender', self.blender.get()), ('--godot', self.godot.get())]:
            if value.strip():
                command.extend([flag, value.strip()])
        self.running = True
        self.button.state(['disabled'])
        self.status.set('Building on this computer…')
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
                self.button.state(['!disabled'])
                self.status.set('House built. Open godot/project.godot to play.' if item == 0
                                else 'Build stopped. See the last message below.')
                break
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
