"""Desktop companion wizard for populating Springfield VR media on Quest 3 or local PC VR.

Requires NO Blender, NO Godot, and NO APK rebuild: extracts wall paintings & posters from your PS3 game
folder/ZIP (or custom PNG folder), converts episodes (auto-detecting SxxEyy, 3x02, Season folders, or
Season 1-10 episode titles), and syncs VHS box art and music albums straight to your headset or PC.
"""
import os
import queue
import subprocess
import sys
import threading
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, messagebox, ttk
from tkinter.scrolledtext import ScrolledText

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'tools'))
from config import load_local, save_local  # noqa: E402


class MediaPopulator:
    def __init__(self, window: tk.Tk):
        self.window = window
        window.title('Springfield VR · Populate media (Quest 3 & PC VR)')
        frame = ttk.Frame(window, padding=16)
        frame.pack(fill='both', expand=True)
        frame.columnconfigure(1, weight=1)
        frame.rowconfigure(7, weight=1)

        settings = load_local()
        self.pictures_src = tk.StringVar(value=settings.get('game_source') or settings.get('house_fbx') or settings.get('game') or '')
        self.episodes_src = tk.StringVar(value=settings.get('episodes', ''))
        self.vhs_src = tk.StringVar(value=settings.get('vhs', ''))
        self.music_src = tk.StringVar(value='')
        self.ep_mode = tk.StringVar(value='sample')
        self.target = tk.StringVar(value='quest')
        self.piano_mode = tk.StringVar(value='auto')
        self.status = tk.StringVar(value='Select any media folders below (leave unused rows blank) and click Populate & Sync.')
        self.messages: queue.Queue = queue.Queue()
        self.running = False

        def row(i: int, label: str, variable: tk.StringVar, pickers: list):
            ttk.Label(frame, text=label).grid(row=i, column=0, sticky='w', padx=(0, 8))
            ttk.Entry(frame, textvariable=variable, width=48).grid(row=i, column=1, sticky='ew', pady=4)
            for col, (title, picker) in enumerate(pickers, 2):
                def choose(var=variable, get_path=picker):
                    path = get_path()
                    if path:
                        var.set(path)
                ttk.Button(frame, text=title, command=choose).grid(row=i, column=col, padx=(4, 0))

        row(0, 'Wall pictures (PS3 game or PNGs)', self.pictures_src, [
            ('Folder…', lambda: filedialog.askdirectory(title='Select PS3 game folder or custom pictures folder')),
            ('ZIP…', lambda: filedialog.askopenfilename(title='Select PS3 game ZIP', filetypes=[('ZIP archive', '*.zip')]))])
        row(1, 'TV episodes (Seasons 1–10)', self.episodes_src, [
            ('Folder…', lambda: filedialog.askdirectory(title='Select your TV episodes folder'))])
        row(2, 'VHS season covers (S01..S10)', self.vhs_src, [
            ('Folder…', lambda: filedialog.askdirectory(title='Select folder of Season 1-10 cover images'))])
        row(3, 'Record album (MP3/OGG/WAV)', self.music_src, [
            ('Album…', lambda: filedialog.askdirectory(title='Select an album folder to add to the stereo shelf'))])

        opts = ttk.Frame(frame)
        opts.grid(row=4, column=0, columnspan=4, sticky='ew', pady=(8, 4))
        ttk.Label(opts, text='Target:').pack(side='left', padx=(0, 6))
        ttk.Radiobutton(opts, text='Quest 3 (over USB)', variable=self.target, value='quest').pack(side='left', padx=(0, 14))
        ttk.Radiobutton(opts, text='This PC (local VR)', variable=self.target, value='pc').pack(side='left', padx=(0, 22))
        ttk.Label(opts, text='Episodes:').pack(side='left', padx=(0, 6))
        ttk.Radiobutton(opts, text='2 per season (fast)', variable=self.ep_mode, value='sample').pack(side='left', padx=(0, 10))
        ttk.Radiobutton(opts, text='All Seasons 1–10', variable=self.ep_mode, value='all').pack(side='left', padx=(0, 10))
        ttk.Radiobutton(opts, text='Skip episodes', variable=self.ep_mode, value='skip').pack(side='left')

        row_audio = ttk.Frame(frame)
        row_audio.grid(row=5, column=0, columnspan=4, sticky='ew', pady=4)
        ttk.Radiobutton(row_audio, text='Audio clips only', variable=self.ep_mode, value='clips').pack(side='left')
        ttk.Label(row_audio, text='Player piano').pack(side='left', padx=(22, 6))
        for value, label in [('auto', 'Automatic'), ('filter', 'Quick spatial'), ('mix', 'Original mix')]:
            ttk.Radiobutton(row_audio, text=label, variable=self.piano_mode, value=value).pack(side='left', padx=(0, 8))
        ttk.Button(row_audio, text='Get DeFormer…', command=self.get_deformer).pack(side='left')
        ttk.Button(row_audio, text='Link existing…', command=self.link_deformer).pack(side='left', padx=4)
        self.pending_deformer = None

        bar = ttk.Frame(frame)
        bar.grid(row=6, column=0, columnspan=4, sticky='ew', pady=8)
        self.button = ttk.Button(bar, text='Populate & Sync', command=self.start)
        self.button.pack(side='left', padx=(0, 12))
        ttk.Label(bar, textvariable=self.status, wraplength=540).pack(side='left')

        self.log = ScrolledText(frame, height=15, width=82, state='disabled')
        self.log.grid(row=7, column=0, columnspan=4, sticky='nsew')
        window.protocol('WM_DELETE_WINDOW', self.close)

    def get_deformer(self):
        if self.running:
            return
        if messagebox.askyesno('Optional DeFormer-S',
                'Use the NVIDIA accelerator for piano clips? Quick spatial already works offline.\n\n'
                'The next episode sync will download several GB from PyTorch, PyPI, GitHub and Hugging Face. '
                'Allow 12 GiB free for setup. Audio stays on this computer.\n\n'
                'DeFormer by Or Tal and Yossi Adi, Meta • CC BY-NC 4.0 • Noncommercial use only.\n'
                'https://creativecommons.org/licenses/by-nc/4.0/', default='no'):
            self.piano_mode.set('auto')
            self.pending_deformer = ['--get-deformer']
            self.status.set('Next episode sync will install DeFormer-S. Quick spatial skips the download.')

    def link_deformer(self):
        if self.running:
            return
        python = filedialog.askopenfilename(title='Choose the Python executable with DeFormer installed')
        if not python:
            return
        model = filedialog.askopenfilename(title='Choose official DeFormer-S or M weights (CC BY-NC 4.0)',
                                           filetypes=[('DeFormer checkpoint', '*.pt')])
        if model:
            self.piano_mode.set('auto')
            self.pending_deformer = ['--deformer', python, model]
            self.status.set('DeFormer selected. Populate & Sync will check it and remember it on this computer.')

    def start(self):
        if self.running:
            return
        to_pc = self.target.get() == 'pc'
        pc_flag = ['--pc'] if to_pc else []
        steps: list[tuple[str, list[str]]] = []

        clips_only = self.ep_mode.get() == 'clips'
        if clips_only and not self.episodes_src.get().strip():
            self.status.set('Pick a TV episode folder for the audio clips.')
            return

        pic = self.pictures_src.get().strip()
        if pic and not clips_only:
            steps.append(('Wall pictures & posters', [sys.executable, '-u', str(ROOT / 'tools/media.py'), 'pictures', pic, *pc_flag]))

        ep = self.episodes_src.get().strip()
        if ep and self.ep_mode.get() != 'skip':
            settings = load_local()
            settings['episodes'] = ep
            save_local(settings)
            if not clips_only:
                ep_args = ['--all'] if self.ep_mode.get() == 'all' else ['--per-season', '2']
                steps.append(('TV episodes', [sys.executable, '-u', str(ROOT / 'tools/media.py'), 'episodes', '--folder', ep, *ep_args, *pc_flag]))
            if self.piano_mode.get() == 'auto' and self.pending_deformer:
                steps.append(('Optional DeFormer', [sys.executable, '-u', str(ROOT / 'tools/setup.py'),
                                                    *self.pending_deformer]))
                self.pending_deformer = None
            steps.append(('Phone & easter-egg audio clips', [sys.executable, '-u', str(ROOT / 'tools/media.py'),
                                                            'clips', '--piano-mode', self.piano_mode.get(), *pc_flag]))

        vhs_dir = self.vhs_src.get().strip()
        if vhs_dir and not clips_only:
            steps.append(('VHS season box art', [sys.executable, '-u', str(ROOT / 'tools/media.py'), 'vhs', vhs_dir, *pc_flag]))

        mus_dir = self.music_src.get().strip()
        if mus_dir and not clips_only:
            p = Path(mus_dir)
            settings = load_local()
            settings['music'] = str(p.parent)
            save_local(settings)
            steps.append(('Record player album', [sys.executable, '-u', str(ROOT / 'tools/media.py'), 'music', p.name, *pc_flag]))

        if not steps:
            self.status.set('Pick at least one source folder or ZIP above first.')
            return

        self.running = True
        self.button.state(['disabled'])
        self.status.set('Syncing media…')
        self.log.configure(state='normal')
        self.log.delete('1.0', 'end')
        self.log.configure(state='disabled')
        threading.Thread(target=self.run_steps, args=(steps,), daemon=True).start()
        self.window.after(100, self.poll)

    def run_steps(self, steps: list[tuple[str, list[str]]]):
        rc = 0
        for label, cmd in steps:
            self.messages.put(f'=== {label} ===\n')
            try:
                with subprocess.Popen(
                    cmd, cwd=ROOT, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace',
                    env={**os.environ, 'PYTHONIOENCODING': 'utf-8'},
                    creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0),
                ) as proc:
                    for line in proc.stdout:
                        self.messages.put(line)
                    code = proc.wait()
                    if code != 0:
                        if label == 'Optional DeFormer':
                            self.messages.put('Could not link DeFormer. Continuing with the previous piano settings.\n')
                            continue
                        rc = code
                        break
            except OSError as exc:
                self.messages.put(str(exc) + '\n')
                rc = 1
                break
        self.messages.put(rc)

    def poll(self):
        self.log.configure(state='normal')
        while not self.messages.empty():
            item = self.messages.get_nowait()
            if isinstance(item, int):
                self.running = False
                self.button.state(['!disabled'])
                self.status.set('All selected media synced! Launch Springfield VR to enjoy.' if item == 0
                                else 'Stopped with an error. Check the log below.')
                break
            self.log.insert('end', item)
            self.log.see('end')
        self.log.configure(state='disabled')
        if self.running:
            self.window.after(100, self.poll)

    def close(self):
        if self.running:
            self.status.set('Sync is still running. Keep this window open until it finishes.')
        else:
            self.window.destroy()


if __name__ == '__main__':
    root = tk.Tk()
    MediaPopulator(root)
    root.mainloop()
