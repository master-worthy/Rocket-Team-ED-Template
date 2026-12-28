# The layout of the Rocket Team ED template.
# Change values here, save the file, then run Rebuild_Template.bat. README.md in this folder explains how.
#
# Distances are in millimetres. Text sizes are in points.
# Anything after a # is only a note.

@{
    # ------------------------------------------------------------------ Pages
    # Each line here makes one page. They all get the same border, title block and logo.
    # Name becomes part of the file name, so use only letters, digits and _

    Pages = @(
        @{ Name = 'A4_Landscape'; Width = 297; Height = 210 }
        @{ Name = 'A4_Portrait';  Width = 210; Height = 297 }
    )

    # The team's own email. Everyone can choose it as the contact in the Rocket Team ED window.
    # A change here doesn't need a rebuild, only an upload to GitHub.
    TeamEmail = 'iitbrocketteam@gmail.com'

    Margin = 2.5        # from the edge of the page to the thick border

    # 'first angle', 'third angle', or 'same as SolidWorks' to copy it from this PC's normal drawings
    Projection = 'same as SolidWorks'

    # ------------------------------------------------------------------ Title block
    # It always sits in the bottom-right corner of the border, whatever the page size.
    # X and Y start at its bottom-left corner: X goes right, Y goes up. See images\title-block-grid.png.

    BlockWidth  = 160
    BlockHeight = 45

    # Thin lines: from X, Y to X, Y
    Lines = @(
        '  0, 45,  160, 45'     # across, above Title
        '  0, 30,  160, 30'     # across, under Title
        '  0, 20,  160, 20'     # across, under Unit, Material and Date
        '  0, 10,  125, 10'     # across, under Revision and Standard

        '  0,  0,    0, 45'     # up, left edge of the title block
        ' 40, 30,   40, 45'     # up, after the word Title
        ' 15, 20,   15, 30'     # up, after the word Unit
        ' 30,  0,   30, 30'     # up, after mm, Revision and Drawn By
        ' 55, 10,   55, 30'     # up, after Material and the revision
        '110, 20,  110, 30'     # up, after the material
        ' 85, 10,   85, 20'     # up, after the word Standard
        ' 75,  0,   75, 10'     # up, after the name
        ' 95,  0,   95, 10'     # up, after the word Contact
        '125,  0,  125, 30'     # up, left edge of the logo
    )

    # Headings that never change. X, Y is the top-left corner of the text.
    Headings = @(
        @{ Text = 'Title';     X =   1.3; Y = 41.7; Size = 24 }
        @{ Text = 'Unit';      X =   2.0; Y = 28.4; Size = 18 }
        @{ Text = 'Material';  X =  32.0; Y = 28.4; Size = 18 }
        @{ Text = 'Date';      X = 111.2; Y = 28.1; Size = 18 }
        @{ Text = 'Revision';  X =   2.5; Y = 18.5; Size = 20 }
        @{ Text = 'Standard';  X =  57.0; Y = 18.5; Size = 20 }
        @{ Text = 'Drawn By';  X =   2.0; Y =  8.7; Size = 18 }
        @{ Text = 'Contact';   X =  76.1; Y =  7.8; Size = 15 }
    )

    # Boxes people can type in. Text is what every new drawing starts with. X, Y is the top-left corner.
    # Keep 'Your Name' and 'Phone No.' exactly like this: the Rocket Team ED window swaps them for each person's details.
    Boxes = @(
        @{ Text = 'mm';                X = 17.3; Y = 27.3; Size = 16 }
        @{ Text = 'Aluminum 6061- T6'; X = 57.8; Y = 27.0; Size = 16 }
        @{ Text = 'v1';                X = 39.4; Y = 17.4; Size = 16 }
        @{ Text = 'ISO';               X = 99.9; Y = 17.4; Size = 16 }
        @{ Text = 'Your Name';         X = 33.3; Y =  7.6; Size = 16 }
        @{ Text = 'Phone No.';         X = 96.7; Y =  7.1; Size = 14 }
    )

    # Text SolidWorks fills in by itself. Here X is the middle of the text.
    Automatic = @(
        @{ Text = '$PRPSHEET:"SW-File Name(File Name)"'; X =  97.7; Y = 40.5; Size = 22 }     # Title: the file name of the part or assembly
        @{ Text = '$PRP:"SW-Short Date(Short Date)"';    X = 143.0; Y = 27.0; Size = 16 }     # Date
    )

    # logo.png is centred in this area. It is scaled to fit and never stretched.
    Logo = @{ X = 125.2; Y = 0.6; Width = 34.2; Height = 19.2 }

    HeadingFont = 'MS UI Gothic'
    BoxFont     = 'Century Gothic'      # used for the boxes and the automatic text
}
