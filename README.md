# Rocket Team ED template

The team's engineering drawing (ED) pages for SolidWorks, with the border, title block and logo already on them. There's an **A4 landscape** and an **A4 portrait** page. They work in **SolidWorks 2025 and newer**.

![The A4 landscape and A4 portrait pages, with the title block in the bottom-right corner](images/preview.png)

**On this page:** [Install](#install) | [Make a drawing](#make-a-drawing) | [Name and contact](#name-and-contact) | [Update](#update) | [New SolidWorks version](#new-solidworks-version) | [Fix a problem](#fix-a-problem) | [Install by hand](#install-by-hand) | [Remove it](#remove-it)

**Want to change the logo, the layout, the page sizes or the default text?** See the guide in [change-the-template](change-the-template/README.md).

## Install

You need Windows, and SolidWorks 2025 or newer that has been opened at least once.

1. **Open PowerShell.** Press the Windows key, type `powershell`, and press Enter. Don't use "Run as administrator".
2. **Paste this line and press Enter.** It gets the newest version from GitHub and installs it.

    ```
    irm https://raw.githubusercontent.com/master-worthy/Rocket-Team-ED-Template/HEAD/online.ps1 | iex
    ```

3. **Fill in your details** in the window that opens: your full name, first name, initials (or any display name), phone and email. Then click **Save**. They stay on your PC, and you can [edit them later](#name-and-contact).

If Windows asks for permission to make changes, click **Yes**. You only see this if Windows protects the SolidWorks folder on your PC.

### Install from a download

Use this if you got the folder from the team drive, or if the line above doesn't work.

1. **Download it.** On GitHub, click the green **Code** button, then **Download ZIP**. On the team drive, download the whole folder.
2. **Extract it.** Right-click the ZIP and choose **Extract All**. It doesn't work from inside the ZIP.
3. **Double-click `Install.bat`** in the extracted folder. Windows may show it as just "Install". If it says **"Windows protected your PC"** and you got this from the team's own GitHub or drive, click **More info**, then **Run anyway**.

Then fill in your details as above. For a lab PC or a script, open a terminal in the extracted folder and use one of these:

```
.\Install.bat -Name "Asha Rao" -Phone 9876543210 -Email asha@example.com
.\Install.bat -NoQuestions
.\Install.bat -PagesOnly
```

`-PagesOnly` leaves out the Rocket Team ED window.

### What it puts on your PC

There are two pages, `Rocket_Team_ED_A4_Landscape` and `Rocket_Team_ED_A4_Portrait`. Each one comes as a `.slddrt` file and a `.DRWDOT` file.

| Files | Folder | Why |
|---|---|---|
| Both `.slddrt` files | `C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2025\lang\english\sheetformat` | Puts the pages in the sheet size list |
| Both `.DRWDOT` files | `C:\ProgramData\SOLIDWORKS\SOLIDWORKS 2025\templates` | Puts them under File > New > Advanced |
| Both `.slddrt` files again | `C:\ProgramData\RocketTeam` | Gives extra sheets in a drawing the same page |
| The Rocket Team ED window and your details | `%LOCALAPPDATA%\RocketTeamED` | Puts your name and contact on each drawing |

If you have several SolidWorks versions, it does the first two for each version from 2025 on. The Rocket Team ED window is in the Start menu. It starts together with Windows and waits next to the clock. It only looks at SolidWorks while you're working in it, and once a day it asks GitHub if there's a newer version.

It also changes one SolidWorks setting: under **Tools > Options > Default Templates**, it chooses **Prompt user to select document template**. That's what makes the pages show up under Make Drawing from Part and Make Drawing from Assembly. SolidWorks then also asks for a template in a few other cases, such as when you mirror a part.

## Make a drawing

Pick any of these. You get the same page.

**From an open part or assembly:** File > **Make Drawing from Part** (or **from Assembly**), then pick **Rocket_Team_ED_A4_Landscape** or **Rocket_Team_ED_A4_Portrait**. This also sets millimetres, the ISO standard and the projection angle, so everyone's drawings match.

**Without one open:** File > New > **Advanced**, then pick one of the same two pages. It sets the same things.

**From the sheet size list (A0, A1 and so on):** File > New > **Drawing**, untick **Only show standard formats**, and pick one of the two pages. This brings in only the page. The units and the projection angle come from your own SolidWorks, so check that the bottom-right corner says **MMGS**, and that the projection (right-click the sheet > **Properties**) is the one your team uses. The "mm" in the title block is just text and doesn't set the units.

Then:

1. The Rocket Team ED window asks which name and contact to use. Choose them and click **Put it in the drawing**.
2. Place the views. If you started without one open, click **Browse** and choose the part or assembly first.
3. Double-click the title block, type over whatever else needs changing, and click the green tick.
4. Save it as a normal drawing.

**Title** fills in by itself once a part or assembly is on the page. It is that file's name. **Date** gets the day you put your name in, and stays that way.

**Check the material and revision every time.** Every new drawing starts with "Aluminum 6061- T6" and "v1", even if your part is something else or the drawing shows an assembly.

**To switch a drawing between landscape and portrait,** right-click an empty part of the sheet, choose **Properties**, untick **Only show standard formats**, pick the other page, and click **Apply Changes**. Then move your views to fit.

## Name and contact

The Rocket Team ED window pops up for every drawing that has no name in it yet. It offers your full name, first name or initials, and your phone, your email or the IITBRT email. It remembers what you chose last time.

- **To change them on the drawing that's open:** find **Rocket Team ED** in the Start menu, or click the rocket next to the clock. It works on older Rocket Team drawings too.
- **To change your details:** click **My details** in that window.
- **To type it yourself, or if the window doesn't come up:** double-click the title block, type your name and contact, and click the green tick. This always works, because the boxes are part of the page.

Text that's too long gets smaller by itself, and larger again when you shorten it. A very long one goes on two lines. This also works for the material and the title, a few seconds after you change them.

## Update

The Rocket Team ED window tells you when there's a new version. Click the message to install it. You can also click **Check for updates** in the window, or paste [the install line](#install) again. Your details stay as they are.

Drawings you've already made keep their old page. To switch one over, right-click an empty part of the sheet, choose **Properties**, click **Browse**, pick the matching `.slddrt` file, then **Apply Changes**. Check the title block afterwards, because you may have to type some of it again.

## New SolidWorks version

Nothing needs to be rebuilt. Newer versions can open templates from older ones.

1. Open the new SolidWorks once, then close it.
2. [Install the template](#install) again. It finds every SolidWorks version from 2025 on by itself.

It doesn't work the other way round: a template saved in a newer version won't open in an older one. The installer checks for this and tells you if it happens.

## Fix a problem

| What you see | What to do |
|---|---|
| The Rocket Team pages aren't in the sheet size list | Untick **Only show standard formats**. If it's still missing, restart SolidWorks. If that doesn't help, go to Tools > Options > File Locations, choose **Sheet Formats**, and add the `sheetformat` folder from the table above. |
| You see big Part, Assembly and Drawing buttons instead of a list | Click **Advanced** in the bottom-left corner. The Rocket Team pages are listed there. |
| They aren't in the list under Make Drawing from Part or Assembly | In Tools > Options > Default Templates, choose **Prompt user to select document template**. |
| They aren't under File > New > Advanced | In Tools > Options > File Locations, choose **Document Templates** and add the `templates` folder from the table above. |
| The sheet size list never appears | Your normal drawing template already has a page in it. In Tools > Options > Default Templates, set **Drawings** to `Drawing.drwdot` in the `templates` folder. Or use one of the other ways to [make a drawing](#make-a-drawing). |
| "The sheet format could not be located" when you add a sheet | Click **Browse** and pick the page you're using in `C:\ProgramData\RocketTeam`. |
| Title is empty | Place a view of a saved part or assembly first, then press Ctrl+Q. |
| Date is empty | Put your name in with the Rocket Team ED window. The date goes in together with it. |
| Double-clicking the title block does nothing | In the tree on the left, open Sheet1 > Sheet Format, right-click **Title Block Table**, and choose **Enter Title Block Data**. |
| Dimensions are in inches | Click the units in the bottom-right corner of SolidWorks and choose **MMGS**. |
| The border is cut off when you print | Most printers can't print right up to the edge of the paper. In **File > Page Setup**, choose **Scale to fit**. |
| The Rocket Team ED window doesn't come up for a new drawing | Open **Rocket Team ED** from the Start menu. It only pops up by itself while the title block still says "Your Name" or "Phone No.". Also check that SolidWorks isn't running as administrator. |
| "Windows keeps this window away from SolidWorks" | Restart the PC, then open SolidWorks normally, not as administrator. |
| "SolidWorks didn't take it" | Finish or cancel the command that's open in SolidWorks, then try again. |
| "The Rocket Team ED window could not be set up" | The pages are installed and work. Type your name in each drawing, or try [installing](#install) again. |
| "Skipping SolidWorks 2025: this template needs SolidWorks 2026 or newer" | Someone saved the template in a newer version. Ask whoever looks after it to rebuild it in the older one. |
| The pages disappeared after a SolidWorks update | [Install it](#install) again. |
| The line for PowerShell doesn't work | Check your internet connection. Some networks block the address in it, so try your phone's hotspot, or [install from a download](#install-from-a-download). |
| Windows won't run `Install.bat`, or says that running scripts is disabled | [Install by hand](#install-by-hand). |

## Install by hand

1. Open File Explorer, paste the first folder from [the table above](#what-it-puts-on-your-pc) into the address bar, and press Enter. (`ProgramData` is hidden, so you can't click your way there.) If your SolidWorks isn't 2025, change the year in the path.
2. Copy the two `.slddrt` files from the `template` folder into it.
3. Do the same for the next two rows of the table. Create the `RocketTeam` folder if it isn't there.
4. In SolidWorks, go to Tools > Options > Default Templates and choose **Prompt user to select document template**.

You won't have the Rocket Team ED window this way, so type your name in each drawing.

## Remove it

Click **Remove from this PC** in the Rocket Team ED window. If you don't have that window, paste this line into PowerShell:

```
irm https://raw.githubusercontent.com/master-worthy/Rocket-Team-ED-Template/HEAD/remove.ps1 | iex
```

It deletes the pages, the window and your details. Drawings you've already made keep working.

## What's in this folder

| Item | What it is |
|---|---|
| `online.ps1` | The online installer. The line under [Install](#install) runs it. |
| `Install.bat` | The installer for a downloaded copy |
| `remove.ps1` | Removes everything again |
| `template` | The SolidWorks files it installs |
| `app` | The Rocket Team ED window |
| `change-the-template` | Guide and tools for changing the logo, layout, page sizes or default text |
| `scripts` | The code behind the installer |
| `images` | Pictures used in the guides |
