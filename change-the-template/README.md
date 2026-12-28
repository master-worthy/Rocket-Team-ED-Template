# Changing the template

This folder is for whoever looks after the template. If you only want to use it, go back to the [main page](../README.md).

**On this page:** [Before you start](#before-you-start) | [Two ways to change it](#two-ways-to-change-it) | [Way 1: rebuild it](#way-1-rebuild-it) | [Recipes](#recipes) | [Way 2: by hand](#way-2-by-hand-in-solidworks) | [Test it](#test-it) | [Share it](#share-it) | [Newer SolidWorks versions](#newer-solidworks-versions) | [If the rebuild stops](#if-the-rebuild-stops)

## Before you start

**Use the oldest SolidWorks version that anyone on the team still has.** Right now that's **2025**. A file saved in 2026 can't be opened in 2025.

There are two pages, A4 landscape and A4 portrait. Each page is two files in the `template` folder, and they always have to match:

| File | What it is |
|---|---|
| `Rocket_Team_ED_A4_Landscape.slddrt` | The page itself: border, title block and logo |
| `Rocket_Team_ED_A4_Landscape.DRWDOT` | A ready-made drawing with that page on it, set to mm and ISO |

The portrait page has the same two files, with `Portrait` in the name.

Three things have to stay as they are, or `Install.bat` stops working properly:

- the start of the file names, `Rocket_Team_ED_`
- the text **Your Name** in the Drawn By box
- the text **Phone No.** in the Contact box

The installer looks for those two texts and swaps them for each person's own details. So never save the template with a real name or number in it.

## Two ways to change it

| | Way 1: rebuild it | Way 2: by hand |
|---|---|---|
| **Good for** | Logo, default text, page sizes, moving things, new boxes | A quick change you'd rather judge by eye |
| **What you do** | Edit a text file, then double-click | Edit in SolidWorks, then save both files, for each page |
| **Do all the files match?** | Always, on every page | Only if you save every one of them |

Use Way 1 if you can.

> **Don't mix them up.** A rebuild starts from `layout.psd1` every time. Anything you changed only by hand is gone after the next rebuild, so write hand-made changes into `layout.psd1` too.

## Way 1: rebuild it

1. Get the newest copy of the whole folder from GitHub or the team drive.
2. Make your change in this folder:
    - `logo.png` is the logo.
    - `layout.psd1` is everything else: pages, lines, texts and positions. Right-click it and open it with Notepad. See the [recipes](#recipes).
3. Save the file. Close any Rocket Team drawing or template that's open in SolidWorks.
4. Double-click **`Rebuild_Template.bat`**. SolidWorks opens and draws every page by itself. At each page a message asks you to look at the logo. Click **OK** if there's no thick dashed line next to it. If there is one, the message says how to put it away. Apart from that, leave SolidWorks alone until the window says **Done**.
5. Read the summary. It shows the page sizes, the projection angle, and which SolidWorks versions can use the result.
6. [Test it](#test-it), then [share it](#share-it).

If something goes wrong, the window says why and puts the old files back. A failed rebuild never leaves you with a broken template.

### How positions work

![The title block with a ruler along the bottom and left edges](../images/title-block-grid.png)

- Everything is in millimetres, measured from the **bottom-left corner of the title block**. X goes right and Y goes up.
- A line goes from one point to another: `' 40, 30,   40, 45'` runs from X 40, Y 30 up to X 40, Y 45.
- Text is placed by its **top-left corner**. The Part Name and Date values are different: they're centred, so their X is the middle.
- `Size` is the text size in points, as in Word.
- The title block always sits in the bottom-right corner of the border, whatever the page size. A change to it shows up on every page.

## Recipes

Each one is a change in `layout.psd1`, unless it says otherwise. After any of them, run `Rebuild_Template.bat`.

### New logo

Save the new logo as `logo.png` in this folder, replacing the old one. Any size or shape works. It's scaled to fit, never stretched, and a transparent background turns white.

### Different default material, unit, revision or standard

Find `Boxes` and change the text between the quotes:

```
@{ Text = 'Aluminum 6061- T6'; X = 57.8; Y = 27.0; Size = 16 }
```

### Add another page size

Add a line to `Pages`. This one adds A3 landscape:

```
@{ Name = 'A3_Landscape'; Width = 420; Height = 297 }
```

The border and the title block place themselves, and `Install.bat` picks up the new page without any changes. To drop a page, delete its line. `Name` can only have letters, digits and `_`.

### Border gets cut off when printing

The border is 2.5 mm from the edge of the paper, which is closer than most printers can print. People can print with **Scale to fit**, or you can move the border in for everyone:

```
Margin = 5
```

### First or third angle projection

```
Projection = 'first angle'
```

You can use `'first angle'`, `'third angle'` or `'same as SolidWorks'`. The last one copies whatever the normal drawings on your PC use. This only affects drawings started with File > New > Advanced. With the sheet size list, each person's own SolidWorks setting decides.

### Move or resize some text

Change its `X`, `Y` or `Size`. `Size` has to be a whole number.

### Rename a heading

Find it under `Headings` and change the text between the quotes.

### Add a new box

This example adds a row with **Checked By** and **Approved By** on top of the title block.

1. Make the title block 10 mm taller:

    ```
    BlockHeight = 55
    ```

2. Add these to `Lines`:

    ```
    '  0, 55,  160, 55'     # across, new top edge
    '  0, 45,    0, 55'     # up, left edge of the new row
    ' 35, 45,   35, 55'     # up, after the words Checked By
    ' 80, 45,   80, 55'     # up, after the checker's name
    '118, 45,  118, 55'     # up, after the words Approved By
    ```

3. Add the fixed words to `Headings`:

    ```
    @{ Text = 'Checked By';  X =  2.0; Y = 53.7; Size = 18 }
    @{ Text = 'Approved By'; X = 82.0; Y = 53.7; Size = 18 }
    ```

4. Add the boxes people type in to `Boxes`:

    ```
    @{ Text = 'Checker';  X =  37.5; Y = 52.6; Size = 16 }
    @{ Text = 'Approver'; X = 120.5; Y = 52.6; Size = 16 }
    ```

Every text has to be different, because that's how the tool tells the boxes apart.

### Fill a box from the part instead of typing it

SolidWorks can read a value from the part's own properties (File > Properties > Custom). Take the box out of `Boxes` and add it to `Automatic`, with the property's name inside:

```
@{ Text = '$PRPSHEET:"Material"'; X = 82.5; Y = 27.0; Size = 16 }
```

Here X is the middle of the text. The box stays empty until the part has a property with exactly that name, so only do this if the whole team fills in that property.

## Way 2: by hand in SolidWorks

Do all of this once for the landscape page and once for the portrait page.

1. Open **SolidWorks 2025**. Choose **File > Open**, set the file type to **All Files**, and open the page's `.DRWDOT` file from the `template` folder.
2. In the tree on the left, right-click **Sheet Format** and choose **Edit Sheet Format**.
3. Make your change. Double-click text to edit it, drag it to move it, and use the Sketch tab to draw lines. If you add a logo, untick **Enable scale tool** before you click the green tick, or a thick dashed line stays on every drawing.
4. If you added text that people should type over, right-click **Sheet Format** again and choose **Title Block Fields**. Click the new text so it joins the list, then click the green tick.
5. Right-click an empty part of the sheet and choose **Edit Sheet**.
6. Choose **File > Save Sheet Format** and save over the page's `.slddrt` file in the `template` folder.
7. Choose **File > Save**, so the `.DRWDOT` file gets the same change. Then close it.
8. Write the same change into `layout.psd1`, so the next rebuild doesn't undo it.

## Test it

Do this on your own PC before anyone else gets the new version.

1. Run `Install.bat` in the main folder.
2. Start a landscape drawing with File > New > Advanced, and a portrait one from the sheet size list. Both should show your change.
3. Place a part. Part Name and Date should fill in.
4. Double-click the title block. Every box should let you type, including new ones.
5. Type the longest text you expect in each box and check that it fits.
6. Right-click the sheet tab at the bottom and choose **Add Sheet**. The second sheet should have the page too.
7. Save it as a PDF. Check the border, the logo and the text at full size.
8. Right-click the sheet, choose **Properties**, and check the size and the projection angle.

## Share it

1. Open both pages once more and check that they still say **Your Name** and **Phone No.**
2. If the pages look different now, replace `images\preview.png` with a new screenshot. If you moved things in the title block, the ruler picture is out of date too.
3. Upload it:
    - **GitHub website:** open the repository, choose **Add file > Upload files**, and drag in everything *inside* this template folder. Write what you changed and click **Commit changes**.
    - **Git:** `git add -A`, then `git commit -m "New logo"`, then `git push`.
    - **Team drive:** replace the whole folder, so old and new files don't mix.
4. Ask the team to paste the install line again. It always gets the newest version. Anyone who installed from a download downloads it again and runs `Install.bat`.

If a new version turns out to be bad, open the file on GitHub and click **History** to get an older one back.

## Newer SolidWorks versions

**Someone upgrades:** there's nothing to change here. Newer versions open older templates. That person just installs the template again.

**Everyone has moved on, and nobody has 2025 any more:** you can keep using this template as it is. The next time you want to change it:

1. Run `Rebuild_Template.bat` on a PC with the newer version. It uses the oldest SolidWorks it finds.
2. It warns you that older versions won't be able to use the result. Type `y` to go ahead.
3. Change "2025" to the new year in the main README and in this one.

From then on the template needs that version or newer. `Install.bat` reads the version from the files themselves, so it skips anything older and says why.

**You have several versions and want a particular one:** open a terminal in this folder and run, for example:

```
.\Rebuild_Template.bat -Year 2027
```

## If the rebuild stops

The window always says what happened. These are the common ones:

| Message | What to do |
|---|---|
| there is a typing mistake in line 61 or just above it | Open `layout.psd1` in Notepad and press Ctrl+G to jump to the line. Look for a missing quote, bracket, `;` or `=`. |
| ... is outside the title block | An X or Y is too big or negative. Check it against the ruler picture. |
| ... is there twice | Two texts are the same. Change one of them. |
| Boxes needs one box that says 'Your Name' | Put that text back. The installer needs it. |
| ... is in use | Close that file in SolidWorks and try again. |
| the title block doesn't fit on the page | The page's width or height is wrong, or the page is too small for the title block. |
| SolidWorks 2025 or newer was not found | Open SolidWorks once, close it, and try again. |
| A different SolidWorks version is running | Close every SolidWorks window and try again. |

If `layout.psd1` is badly broken, download the last version that worked from GitHub and start again from there.

## What each file does

| File | What it does |
|---|---|
| `layout.psd1` | Page sizes, lines, texts and positions. This is the one you edit. |
| `logo.png` | The logo |
| `Rebuild_Template.bat` | Double-click this to rebuild |
| `rebuild_template.ps1` | The code that draws the pages in SolidWorks. You shouldn't need to touch it. |
