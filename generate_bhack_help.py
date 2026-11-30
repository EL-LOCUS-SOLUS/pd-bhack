#!/usr/bin/env python3

from pathlib import Path

OBJECTS = {
    "bhack.arithmser": "Generate an arithmetic sequence.",
    "bhack.bpf": "Create and edit breakpoint functions.",
    "bhack.chord C4 E4 G4": "Represent and display chord data.",
    "bhack.chord-seq": "Create and edit sequences of chords.",
    "bhack.collect": "Collect elements into a list. Must work with [bhack.iterate]",
    "bhack.copy": "Make an independent copy of nested data.",
    "bhack.define": "Define and store data.",
    "bhack.depth": "Get the nesting depth of a list.",
    "bhack.equal": "Compare both inputs recursively and output 1 or 0.",
    "bhack.filter note": "Filter elements from a list.",
    "bhack.flat": "Flatten a nested list.",
    "bhack.ftom": "Convert frequency in Hz to MIDI pitch.",
    "bhack.get midi": "Retrieve data associated with a field.",
    "bhack.getkey": "Retrieve keys from structured data.",
    "bhack.insert 2": "Insert right-inlet items before an index. Inlet 3 sets the index.",
    "bhack.interp 0.5": "Blend matching data. Inlets 2 and 3 set target and amount.",
    "bhack.invert C4": "Reflect pitches about an axis. The first pitch is the default.",
    "bhack.iterate": "Iterate over elements of a list.",
    "bhack.join 2": "Concatenate lists across inlets and retain nested items.",
    "bhack.length": "Get the length of a list.",
    "bhack.list 2": "Create and manipulate list data.",
    "bhack.load data.dddd": "Load a file on bang or send read followed by a filename.",
    "bhack.mtof": "Convert MIDI pitches or nested MIDI lists to Hz.",
    "bhack.mton": "Convert MIDI pitch to note notation.",
    "bhack.musicxml": "Work with MusicXML data.",
    "bhack.note C4": "Represent and display individual musical notes.",
    "bhack.nth 1": "Retrieve an element by its index.",
    "bhack.nth-random": "Retrieve a random element from a list.",
    "bhack.ntom": "Convert note notation to MIDI pitch.",
    "bhack.op +": "Apply operations to data.",
    "bhack.print": "Print data to the Pd console.",
    "bhack.printkeys": "Print the keys of structured data.",
    "bhack.quantize 120 16 4 4": (
        "Snap durations and optional right-inlet onsets in ms.",
        "Args are BPM, grid denominator, and meter. Send onsets to infer durations.",
    ),
    "bhack.remove 2": "Remove the listed indices. The right inlet sets the indices.",
    "bhack.repeat 3": "Repeat a list or item. The right inlet sets the count.",
    "bhack.retrograde": "Reverse musical events along with their durations and ties.",
    "bhack.reverse": "Reverse the order of a list's top-level items.",
    "bhack.rhythmtree 4 4": "Build from rhythm weights. Use meter, append, remove, clear or bang.",
    "bhack.rotate 1": "Rotate a list left by the step count. Negative steps rotate right.",
    "bhack.save data.dddd": "Save incoming data and bang on success. The right inlet sets the path.",
    "bhack.set midi": "Set one or more data fields.",
    "bhack.shuffle": "Randomize the order of a list's top-level items.",
    "bhack.slice 2 -1": "Keep an inclusive range. Negative indices count back from the end.",
    "bhack.sort": "Sort values or records. Use an optional field and asc or desc.",
    "bhack.str.==": "Compare strings for equality.",
    "bhack.str.sub": "Extract a substring.",
    "bhack.topd": "Convert bhack data to Pd messages.",
    "bhack.transpose 12": "Shift note names or MIDI pitches by a semitone interval.",
    "bhack.type": "Report the type of the incoming data as a symbol.",
    "bhack.voice": "Display and edit rhythmic and melodic notation.",
    "bhack.voicebuilder": "Build musical voice data.",
    "bhack.xml2scofo": "Convert MusicXML data to an OpenScofo score.",
    "bhack.zip 2": "Group list items by position up to the shortest input.",
}

# Default GUI dimensions (width, height), from the Pd-Lua constructors.
GUI_SIZES = {
    "bhack.bpf": (200, 200),
    "bhack.chord": (88, 52),
    "bhack.chord-seq": (200, 80),
    "bhack.note": (60, 52),
    "bhack.voice": (250, 80),
}


def pd_escape(text):
    return (
        text.replace("\\", "\\\\")
        .replace(",", "\\,")
        .replace(";", "\\;")
        .replace("$", "\\$")
    )


def overview(search_path):
    row_height = 25
    gui_gap = 15
    object_x = 20
    description_x = object_x + max(w for w, h in GUI_SIZES.values()) + 50
    y = 85

    lines = [
        f"#X declare {search_path}-lib xlab;",
        "#X obj 550 15 declare -lib xlab;",
        "#X obj 755 15 bhack;",
        "#X text 20 15 BHACK - Object overview;",
        f"#X text {object_x} 38 Object;",
        f"#X text {description_x} 38 Description;",
        "#X text 20 62 List indices start at 1. Set right inlets before triggering the left inlet.;",
    ]

    ordered_objects = sorted(
        OBJECTS.items(),
        key=lambda item: (item[0].split()[0] in GUI_SIZES, item[0]),
    )

    for object_text, description in ordered_objects:
        name = object_text.split()[0]
        lines.append(f"#X obj {object_x} {y} {object_text};")

        if name in GUI_SIZES:
            # Graphical objects do not necessarily display their own name.
            _, height = GUI_SIZES[name]
            lines.append(f"#X text {description_x} {y} {name};")
            lines.append(f"#X text {description_x} {y + 20} {pd_escape(description)};")
            y += height + gui_gap
        else:
            descriptions = (description,) if isinstance(description, str) else description
            for line in descriptions:
                lines.append(f"#X text {description_x} {y} {pd_escape(line)};")
                y += row_height

    # Keep the initial window manageable; Pd scrolls to subsequent objects.
    canvas_height = min(y + 20, 900)
    lines.insert(0, f"#N canvas 100 50 900 {canvas_height} 12;")

    return "\n".join(lines) + "\n"


def main():
    root = Path(__file__).resolve().parent
    for output, search_path in (
        (root / "bhack-help.pd", "-path src "),
        (root / "src" / "bhack-help.pd", ""),
    ):
        output.write_text(overview(search_path), encoding="utf-8")
        print(f"Generated {output} with {len(OBJECTS)} objects.")


if __name__ == "__main__":
    main()
