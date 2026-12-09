"""Plex/Jellyfin-style episode filename & Season 1-10 title resolver for tools/media.py.

Resolves loose or season-grouped video files to canonical 'S01E01'..'S10E23' codes from:
  1. Explicit SxxEyy / s3e2 tags ('S03E02', 's4e12')
  2. NxNN tags ('3x02', '04x12')
  3. Parent 'Season N' folder + leading/episode number ('Season 3/02 - ...', 'Season 04/Episode 12.mkv')
  4. Normalized Season 1-10 episode title substring match (longest title wins so 'Treehouse of Horror V' beats 'Treehouse of Horror')
  5. Unambiguous 3/4-digit 'SEE' / 'SSEE' prefixes ('302 - ...', '1023 - ...', ignoring 264/265/480/720/1080 and 1989-2030 years)
"""
from pathlib import Path
import re

RE_SXXEYY = re.compile(r'(?:^|[^A-Z0-9])S0?(\d{1,2})[\s._-]*E0?(\d{1,2})(?=$|[^0-9])', re.I)
RE_NXNN = re.compile(r'(?:^|[^A-Z0-9])0?(\d{1,2})x(\d{2})(?=$|[^0-9])', re.I)
RE_SEASON_DIR = re.compile(r'(?:^|[^A-Z0-9])(?:SEASON[\s._-]*|S)0?(10|[1-9])(?=$|[^0-9])', re.I)
RE_EP_IN_DIR = re.compile(r'^(?:EP(?:ISODE)?[\s._-]*)?0?(\d{1,2})(?=$|[^0-9])', re.I)
RE_COMPACT = re.compile(r'^(10|[1-9])(\d{2})(?=\s*[-._\s])')

# Factual broadcast titles for Seasons 1-10 (226 episodes) for loose-file matching.
SEASONS_1_TO_10: dict[int, list[str]] = {
    1: [
        "Simpsons Roasting on an Open Fire", "Bart the Genius", "Homer's Odyssey",
        "There's No Disgrace Like Home", "Bart the General", "Moaning Lisa",
        "The Call of the Simpsons", "The Telltale Head", "Life on the Fast Lane",
        "Homer's Night Out", "The Crepes of Wrath", "Krusty Gets Busted",
        "Some Enchanted Evening",
    ],
    2: [
        "Bart Gets an F", "Simpson and Delilah", "Treehouse of Horror",
        "Two Cars in Every Garage and Three Eyes on Every Fish", "Dancin' Homer",
        "Dead Putting Society", "Bart vs. Thanksgiving", "Bart the Daredevil",
        "Itchy & Scratchy & Marge", "Bart Gets Hit by a Car",
        "One Fish, Two Fish, Blowfish, Blue Fish", "The Way We Was",
        "Homer vs. Lisa and the 8th Commandment", "Principal Charming",
        "Oh Brother, Where Art Thou?", "Bart's Dog Gets an F", "Old Money",
        "Brush with Greatness", "Lisa's Substitute", "The War of the Simpsons",
        "Three Men and a Comic Book", "Blood Feud",
    ],
    3: [
        "Stark Raving Dad", "Mr. Lisa Goes to Washington", "When Flanders Failed",
        "Bart the Murderer", "Homer Defined", "Like Father, Like Clown",
        "Treehouse of Horror II", "Lisa's Pony", "Saturdays of Thunder",
        "Flaming Moe's", "Burns Verkaufen der Kraftwerk", "I Married Marge",
        "Radio Bart", "Lisa the Greek", "Homer Alone", "Bart the Lover",
        "Homer at the Bat", "Separate Vocations", "Dog of Death", "Colonel Homer",
        "Black Widower", "The Otto Show", "Bart's Friend Falls in Love",
        "Brother, Can You Spare Two Dimes?",
    ],
    4: [
        "Kamp Krusty", "A Streetcar Named Marge", "Homer the Heretic",
        "Lisa the Beauty Queen", "Treehouse of Horror III", "Itchy & Scratchy: The Movie",
        "Marge Gets a Job", "New Kid on the Block", "Mr. Plow", "Lisa's First Word",
        "Homer's Triple Bypass", "Marge vs. the Monorail", "Selma's Choice",
        "Brother from the Same Planet", "I Love Lisa", "Duffless",
        "Last Exit to Springfield", "So It's Come to This: A Simpsons Clip Show",
        "The Front", "Whacking Day", "Marge in Chains", "Krusty Gets Kancelled",
    ],
    5: [
        "Homer's Barbershop Quartet", "Cape Feare", "Homer Goes to College",
        "Rosebud", "Treehouse of Horror IV", "Marge on the Lam",
        "Bart's Inner Child", "Boy-Scoutz 'n the Hood", "The Last Temptation of Homer",
        "$pringfield", "Homer the Vigilante", "Bart Gets Famous", "Homer and Apu",
        "Lisa vs. Malibu Stacy", "Deep Space Homer", "Homer Loves Flanders",
        "Bart Gets an Elephant", "Burns' Heir", "Sweet Seymour Skinner's Baadasssss Song",
        "The Boy Who Knew Too Much", "Lady Bouvier's Lover",
        "Secrets of a Successful Marriage",
    ],
    6: [
        "Bart of Darkness", "Lisa's Rival", "Another Simpsons Clip Show",
        "Itchy & Scratchy Land", "Sideshow Bob Roberts", "Treehouse of Horror V",
        "Bart's Girlfriend", "Lisa on Ice", "Homer Badman", "Grampa vs. Sexual Inadequacy",
        "Fear of Flying", "Homer the Great", "And Maggie Makes Three", "Bart's Comet",
        "Homie the Clown", "Bart vs. Australia", "Homer vs. Patty and Selma",
        "A Star Is Burns", "Lisa's Wedding", "Two Dozen and One Greyhounds",
        "The PTA Disbands", "'Round Springfield", "The Springfield Connection",
        "Lemon of Troy", "Who Shot Mr. Burns? (Part One)",
    ],
    7: [
        "Who Shot Mr. Burns? (Part Two)", "Radioactive Man",
        "Home Sweet Homediddly-Dum-Doodily", "Bart Sells His Soul", "Lisa the Vegetarian",
        "Treehouse of Horror VI", "King-Size Homer", "Mother Simpson",
        "Sideshow Bob's Last Gleaming", "The Simpsons 138th Episode Spectacular",
        "Marge Be Not Proud", "Team Homer", "Two Bad Neighbors",
        "Scenes from the Class Struggle in Springfield", "Bart the Fink",
        "Lisa the Iconoclast", "Homer the Smithers", "The Day the Violence Died",
        "A Fish Called Selma", "Bart on the Road", "22 Short Films About Springfield",
        "Raging Abe Simpson and His Grumbling Grandson in The Curse of the Flying Hellfish",
        "Much Apu About Nothing", "Homerpalooza", "Summer of 4 Ft. 2",
    ],
    8: [
        "Treehouse of Horror VII", "You Only Move Twice", "The Homer They Fall",
        "Burns, Baby Burns", "Bart After Dark", "A Milhouse Divided",
        "Lisa's Date with Density", "Hurricane Neddy", "El Viaje Misterioso de Nuestro Jomer",
        "The Springfield Files", "The Twisted World of Marge Simpson",
        "Mountain of Madness", "Simpsoncalifragilisticexpiala(Annoyed Grunt)cious",
        "The Itchy & Scratchy & Poochie Show", "Homer's Phobia",
        "Brother from Another Series", "My Sister, My Sitter", "Homer vs. the Eighteenth Amendment",
        "Grade School Confidential", "The Canine Mutiny", "The Old Man and the Lisa",
        "In Marge We Trust", "Homer's Enemy", "The Simpsons Spin-Off Showcase",
        "The Secret War of Lisa Simpson",
    ],
    9: [
        "The City of New York vs. Homer Simpson", "The Principal and the Pauper",
        "Lisa's Sax", "Treehouse of Horror VIII", "The Cartridge Family", "Bart Star",
        "The Two Mrs. Nahasapeemapetilons", "Lisa the Skeptic", "Realty Bites",
        "Miracle on Evergreen Terrace", "All Singing, All Dancing", "Bart Carny",
        "The Joy of Sect", "Das Bus", "The Last Temptation of Krust", "Dumbbell Indemnity",
        "Lisa the Simpson", "This Little Wiggy", "Simpson Tide",
        "The Trouble with Trillions", "Girly Edition", "Trash of the Titans",
        "King of the Hill", "Lost Our Lisa", "Natural Born Kissers",
    ],
    10: [
        "Lard of the Dance", "The Wizard of Evergreen Terrace", "Bart the Mother",
        "Treehouse of Horror IX", "When You Dish Upon a Star", "D'oh-in' in the Wind",
        "Lisa Gets an A", "Homer Simpson in: Kidney Trouble", "Mayored to the Mob",
        "Viva Ned Flanders", "Wild Barts Can't Be Broken", "Sunday, Cruddy Sunday",
        "Homer to the Max", "I'm with Cupid", "Marge Simpson in: Screaming Yellow Honkers",
        "Make Room for Lisa", "Maximum Homerdrive", "Simpsons Bible Stories",
        "Mom and Pop Art", "The Old Man and the C Student", "Monty Can't Buy Me Love",
        "They Saved Lisa's Brain", "Thirty Minutes Over Tokyo",
    ],
}


def _norm(text: str) -> str:
    text = text.lower().replace('&', ' and ').replace('$', 's')
    return re.sub(r'[^a-z0-9]+', ' ', text).strip()


# Pre-sorted longest normalized title first so 'Treehouse of Horror VIII' matches before 'Treehouse of Horror'.
_TITLE_INDEX: list[tuple[str, str]] = sorted(
    [(_norm(title), f'S{season:02d}E{ep:02d}')
     for season, titles in SEASONS_1_TO_10.items()
     for ep, title in enumerate(titles, 1)],
    key=lambda pair: len(pair[0]),
    reverse=True,
)


def parse_episode_code(path: Path) -> str | None:
    """Returns canonical 'S01E01'..'S99E99' for a video file path, or None if unrecognizable."""
    stem = path.stem
    m = RE_SXXEYY.search(stem) or RE_SXXEYY.search(str(path.parent.name + ' ' + stem))
    if m:
        s, e = int(m.group(1)), int(m.group(2))
        if 1 <= s <= 40 and 1 <= e <= 35:
            return f'S{s:02d}E{e:02d}'

    m = RE_NXNN.search(stem)
    if m:
        s, e = int(m.group(1)), int(m.group(2))
        if 1 <= s <= 40 and 1 <= e <= 35:
            return f'S{s:02d}E{e:02d}'

    # Check parent directory for 'Season N' + leading episode number in filename
    for parent in (path.parent.name, path.parent.parent.name if path.parent.parent else ''):
        sm = RE_SEASON_DIR.search(parent)
        if sm:
            em = RE_EP_IN_DIR.search(stem.strip())
            if em:
                s, e = int(sm.group(1)), int(em.group(1))
                if 1 <= e <= len(SEASONS_1_TO_10.get(s, range(30))):
                    return f'S{s:02d}E{e:02d}'

    # Normalized Season 1-10 title match (padded with spaces for whole-word boundary matching)
    norm_stem = f' {_norm(stem)} '
    for norm_title, code in _TITLE_INDEX:
        if len(norm_title) >= 6 and f' {norm_title} ' in norm_stem:
            return code

    # Compact 3/4-digit prefix ('302 - ...' -> S03E02)
    cm = RE_COMPACT.match(stem.strip())
    if cm:
        s, e = int(cm.group(1)), int(cm.group(2))
        raw_num = int(cm.group(0))
        if raw_num not in (264, 265, 480, 720, 1080) and not (1989 <= raw_num <= 2035):
            if 1 <= e <= len(SEASONS_1_TO_10.get(s, [])):
                return f'S{s:02d}E{e:02d}'
    return None
