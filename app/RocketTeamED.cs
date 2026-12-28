// The Rocket Team ED window. It runs quietly next to SolidWorks, asks which name and contact to put on a new
// Rocket Team drawing, and keeps the text in the title block at a size that fits its box.
//
// The installer turns this file into RocketTeamED.exe on each PC, with the compiler that comes with Windows.
// That compiler only knows C# 5, so newer language features don't work here.
//
// SolidWorks is called by name everywhere (see Com). That way one program works with every SolidWorks version.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Dynamic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using BindingFlags = System.Reflection.BindingFlags;
using ParameterModifier = System.Reflection.ParameterModifier;

namespace RocketTeam
{
    static class Program
    {
        // Ways to start it: show (or nothing), background, details, quit
        [STAThread]
        static void Main(string[] args)
        {
            string wish = args.Length > 0 ? args[0].TrimStart('/', '-').ToLowerInvariant() : "show";
            bool first;
            using (Mutex only = new Mutex(true, "RocketTeamED", out first))
            {
                if (!first)
                {
                    if (wish != "background") File.WriteAllText(Files.Wish, wish);    // the one that is running picks this up
                    return;
                }
                if (wish == "quit") return;
                try { File.Delete(Files.Wish); } catch (IOException) { }                  // left over from an earlier run
                try { SetProcessDPIAware(); } catch (EntryPointNotFoundException) { } catch (DllNotFoundException) { }
                ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new App(wish));
            }
        }

        [DllImport("user32.dll")]
        static extern bool SetProcessDPIAware();
    }

    static class Files
    {
        static readonly string folder = AppDomain.CurrentDomain.BaseDirectory;
        public static readonly string Details = Path.Combine(folder, "details.txt");    // what the person filled in
        public static readonly string Layout  = Path.Combine(folder, "layout.txt");     // written by the installer
        public static readonly string Version = Path.Combine(folder, "version.txt");    // which version is installed
        public static readonly string Remove  = Path.Combine(folder, "remove.ps1");
        public static readonly string Online  = Path.Combine(folder, "online.ps1");     // gets the newest version
        public static readonly string Icon    = Path.Combine(folder, "app.ico");
        public static readonly string Wish    = Path.Combine(folder, "wish.txt");
        public static readonly string Measured = Path.Combine(folder, "last-drawing.txt");
        public static readonly string Errors  = Path.Combine(folder, "last-error.txt");

        public static Dictionary<string, string> Read(string path)
        {
            Dictionary<string, string> values = new Dictionary<string, string>();
            if (File.Exists(path))
                foreach (string line in File.ReadAllLines(path))
                {
                    int cut = line.IndexOf('=');
                    if (cut > 0) values[line.Substring(0, cut)] = line.Substring(cut + 1);
                }
            return values;
        }

        // Opens a PowerShell window. It starts in the temp folder, because this program's own folder gets replaced or deleted.
        public static void PowerShell(string arguments)
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                Arguments = "-NoProfile -ExecutionPolicy Bypass " + arguments,
                WorkingDirectory = Path.GetTempPath(),
                UseShellExecute = true
            });
        }
    }

    // One person's details and last choices. They stay in a text file on this PC.
    class Details
    {
        readonly Dictionary<string, string> values = Files.Read(Files.Details);

        string Get(string key, string otherwise) { return values.ContainsKey(key) ? values[key] : otherwise; }

        public string Name          { get { return Get("name", ""); }          set { values["name"] = value; } }
        public string FirstName     { get { string own = Get("firstname", ""); return own != "" ? own : FirstOf(Name); }   set { values["firstname"] = value; } }
        public string Initials      { get { string own = Get("initials", ""); return own != "" ? own : InitialsOf(Name); } set { values["initials"] = value; } }
        public string Phone         { get { return Get("phone", ""); }         set { values["phone"] = value; } }
        public string Email         { get { return Get("email", ""); }         set { values["email"] = value; } }
        public string NameChoice    { get { return Get("namechoice", "full"); }      set { values["namechoice"] = value; } }
        public string OtherName     { get { return Get("othername", ""); }     set { values["othername"] = value; } }
        public string ContactChoice { get { return Get("contactchoice", "phone"); }  set { values["contactchoice"] = value; } }
        public string LastCheck     { get { return Get("lastcheck", ""); }     set { values["lastcheck"] = value; } }
        // Whether SolidWorks already asked for a template before this program made it do that
        public string AskedBefore   { get { return Get("solidworksasked", ""); }     set { values["solidworksasked"] = value; } }

        public void Save() { File.WriteAllLines(Files.Details, values.Select(pair => pair.Key + "=" + pair.Value).ToArray()); }

        // What the first name and the initials are if nobody types something else
        public static string FirstOf(string name) { return name.Split(' ')[0]; }
        public static string InitialsOf(string name)
        {
            return String.Concat(name.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries).Select(part => part.Substring(0, 1).ToUpperInvariant()).ToArray());
        }

        // The ways to write the name: key, text, what it is
        public List<string[]> Names()
        {
            List<string[]> names = new List<string[]>();
            if (Name == "") return names;
            names.Add(new string[] { "full", Name, "Full name" });
            names.Add(new string[] { "first", FirstName, "First name" });
            names.Add(new string[] { "initials", Initials, "Initials" });
            return names;
        }

        // The contacts that are filled in: key, text, what it is
        public List<string[]> Contacts()
        {
            List<string[]> contacts = new List<string[]>();
            if (Phone != "") contacts.Add(new string[] { "phone", Phone, "Phone" });
            if (Email != "") contacts.Add(new string[] { "email", Email, "Email" });
            if (Layout.TeamEmail != "") contacts.Add(new string[] { "team", Layout.TeamEmail, "IITBRT Email" });
            contacts.Add(new string[] { "none", "-", "Leave it out" });
            return contacts;
        }

        public string ChosenName()
        {
            if (NameChoice == "other" && OtherName != "") return OtherName;
            List<string[]> names = Names();
            return names.Count == 0 ? "" : (names.FirstOrDefault(name => name[0] == NameChoice) ?? names[0])[1];
        }

        public string ChosenContact()
        {
            List<string[]> contacts = Contacts();
            return (contacts.FirstOrDefault(contact => contact[0] == ContactChoice) ?? contacts[0])[1];
        }
    }

    // One box in the title block: where it is, in millimetres from the title block's corner, and what fits in it
    class Box
    {
        public string Text;             // what a new drawing starts with
        public double X, Y, Room, Height, Middle;    // Middle: halfway up the box
        public int Size;

        // Century Gothic letter widths for the characters 32 to 126, in thousandths of the text size
        static readonly int[] widths = {
            277, 295, 309, 554, 554, 775, 757, 351, 369, 369, 425, 606, 277, 332, 277, 437, 554, 554, 554, 554, 554, 554, 554, 554,
            554, 554, 277, 277, 606, 606, 606, 591, 867, 740, 574, 813, 744, 536, 485, 872, 683, 226, 482, 591, 462, 919, 740, 869,
            592, 871, 607, 498, 426, 655, 702, 960, 609, 592, 480, 351, 605, 351, 606, 500, 351, 683, 682, 647, 685, 650, 314, 673,
            610, 200, 203, 502, 200, 938, 610, 655, 682, 682, 301, 388, 339, 608, 554, 831, 480, 536, 425, 351, 672, 351, 606 };

        const double Point = 25.4 / 72, LineStep = 1.23;     // a point in millimetres, and the distance between two lines

        // The largest text size that still fits. The text can have more than one line.
        public int SizeFor(string text)
        {
            string[] lines = text.Split('\n');
            double width = lines.Max(line => line.Sum(letter => letter >= 32 && letter < 127 ? widths[letter - 32] : 750)) / 1000.0 * Point;
            int size = Size;
            while (size > 5 && (width * size > Room || Tall(size, lines.Length) > Height)) size--;
            return size;
        }

        public double Tall(int size, int lines) { return size * Point * (1 + LineStep * (lines - 1)); }

        // Where the top of the text goes, so that it stays in the middle of the box
        public double TopFor(int size, int lines) { return Y - Tall(Size, 1) / 2 + Tall(size, lines) / 2; }

        // Text stays on one line. Only if it would get too small to read it goes on two. An email breaks before the @, anything else at a space.
        public string Arrange(string text)
        {
            if (SizeFor(text) >= 6) return text;
            string best = text;
            for (int i = 1; i < text.Length; i++)
            {
                string split = text[i] == '@' ? text.Substring(0, i) + "\n" + text.Substring(i) : text[i] == ' ' ? text.Substring(0, i) + "\n" + text.Substring(i + 1) : null;
                if (split != null && SizeFor(split) > SizeFor(best)) best = split;
            }
            return best;
        }

        // The text as it would be on one line
        public static string Flat(string text) { return (text ?? "").Replace("\r", "").Replace("\n@", "@").Replace("\n", " ").Trim(); }
    }

    // The layout the pages were made with. The installer writes it from change-the-template\layout.psd1.
    static class Layout
    {
        public const string NameText = "Your Name", ContactText = "Phone No.";
        public static readonly List<Box> Boxes = new List<Box>();
        public static readonly Box PartName;
        public static readonly double Margin, BlockWidth;
        public static readonly int AskForTemplate;      // the number SolidWorks uses for its "always use these default templates" setting
        public static readonly string Repository;
        public static readonly string TeamEmail;        // the same for everyone

        static Layout()
        {
            Dictionary<string, string> values = Files.Read(Files.Layout);
            Margin = Number(values, "margin", 2.5);
            BlockWidth = Number(values, "blockwidth", 160);
            AskForTemplate = (int)Number(values, "askfortemplate", 0);
            Repository = values.ContainsKey("repository") ? values["repository"] : "";
            TeamEmail = values.ContainsKey("teamemail") ? values["teamemail"].Trim() : "";
            foreach (string key in values.Keys.Where(key => key.StartsWith("box")).OrderBy(key => key)) Boxes.Add(Parse(values[key]));
            PartName = values.ContainsKey("partname") ? Parse(values["partname"]) : null;
        }

        static double Number(Dictionary<string, string> values, string key, double otherwise)
        {
            double number;
            return values.ContainsKey(key) && Double.TryParse(values[key], NumberStyles.Float, CultureInfo.InvariantCulture, out number) ? number : otherwise;
        }

        // X|Y|Size|Room|Height|Middle|Text
        static Box Parse(string line)
        {
            string[] parts = line.Split(new char[] { '|' }, 7);
            Func<int, double> number = index => Double.Parse(parts[index], CultureInfo.InvariantCulture);
            return new Box { X = number(0), Y = number(1), Size = (int)number(2), Room = number(3), Height = number(4), Middle = number(5), Text = parts[6] };
        }
    }

    // Something inside SolidWorks. C# can call such objects by itself (dynamic), but it first asks for a description
    // that SolidWorks doesn't always have, and fails with "Element not found". This only uses the names.
    class Com : DynamicObject
    {
        readonly object target;
        const BindingFlags Ask = BindingFlags.InvokeMethod | BindingFlags.GetProperty;    // the way Visual Basic does it
        Com(object target) { this.target = target; }

        public static object Wrap(object value)
        {
            object[] many = value as object[];
            if (many != null) return many.Select(one => Wrap(one)).ToArray();
            return value == null || value is Com || value is string || value is ValueType || value is Array ? value : new Com(value);
        }

        object Call(string name, BindingFlags how, object[] values, params ParameterModifier[] changes)
        {
            for (int i = 0; i < values.Length; i++) if (values[i] is Com) values[i] = ((Com)values[i]).target;
            if (!Marshal.IsComObject(target)) how |= BindingFlags.Public | BindingFlags.Instance;
            return Wrap(target.GetType().InvokeMember(name, how, null, target, values, changes.Length == 0 ? null : changes, CultureInfo.InvariantCulture, null));
        }

        public override bool TryInvokeMember(InvokeMemberBinder binder, object[] values, out object result)
        {
            result = Call(binder.Name, Ask, values);
            return true;
        }

        public override bool TryGetMember(GetMemberBinder binder, out object result)
        {
            result = Call(binder.Name, Ask, new object[0]);
            return true;
        }

        public override bool TrySetMember(SetMemberBinder binder, object value)
        {
            Call(binder.Name, BindingFlags.SetProperty, new object[] { value });
            return true;
        }

        // The title of the panel that is open on the left in SolidWorks, or nothing
        public string OpenPanel()
        {
            object[] values = { 0, "", false };
            ParameterModifier all = new ParameterModifier(3);
            all[0] = all[1] = all[2] = true;        // SolidWorks fills these in
            Call("GetRunningCommandInfo", BindingFlags.InvokeMethod, values, all);
            return values[1] as string;
        }
    }

    // The Rocket Team title block on the sheet that is open in SolidWorks right now
    class TitleBlock
    {
        class Field { public Box Box; public dynamic Note; public string Text; }

        dynamic solidWorks, drawing;
        readonly List<Field> fields = new List<Field>();

        public string Title, Key, PartName = "";
        double left;        // where the title block starts, in millimetres

        TitleBlock() { }

        // Why there is no Rocket Team drawing in front, for the message in the window
        public static string Problem = "";
        static TitleBlock Nothing(string problem) { Problem = problem; return null; }

        // Returns null when there is no Rocket Team drawing in front
        public static TitleBlock Current()
        {
            const string OtherPage = "This drawing isn't on a Rocket Team A4 page.\nMake a new one, or change the page under sheet Properties.";
            dynamic solidWorks = Com.Wrap(RunningSolidWorks());
            if (solidWorks == null)
                return Nothing(Process.GetProcessesByName("SLDWORKS").Length == 0 ? "SolidWorks isn't open."
                    : "Windows keeps this window away from SolidWorks, because one of the two runs as administrator.\nRestart the PC, then open SolidWorks normally.");
            dynamic document = solidWorks.ActiveDoc;
            if (document == null) return Nothing("There is no drawing open in SolidWorks.");
            string path = document.GetPathName() ?? "";
            if (path.EndsWith(".drwdot", StringComparison.OrdinalIgnoreCase)) return Nothing("This is the template file itself.\nIn SolidWorks, use File > Make Drawing from Part.");
            if (path != "" && !path.EndsWith(".slddrw", StringComparison.OrdinalIgnoreCase)) return Nothing("Click on the drawing in SolidWorks first. A part or assembly is in front now.");

            dynamic sheet;
            try { sheet = document.GetCurrentSheet(); }
            catch (Exception) { return Nothing("Click on the drawing in SolidWorks first. A part or assembly is in front now."); }
            if (sheet == null) return Nothing("There is no drawing open in SolidWorks.");
            dynamic table = sheet.TitleBlock;
            object[] notes = table == null ? null : table.GetNotes() as object[];
            bool all = notes == null;
            if (all)
            {
                // SolidWorks doesn't list the boxes. Look through every text on the page, if it is ours.
                notes = document.GetFirstView().GetNotes() as object[];
                if (notes == null || !new string[] { "Drawn By", "Contact", "Revision" }.All(heading => notes.Any(note => Box.Flat((string)((dynamic)note).GetText()) == heading))) notes = null;
            }
            if (notes == null) return Nothing(OtherPage);
            double[] page = sheet.GetProperties2() as double[];
            if (page == null) return Nothing(OtherPage);

            TitleBlock block = new TitleBlock();
            block.solidWorks = solidWorks;
            block.drawing = document;
            block.Title = document.GetTitle();
            block.Key = block.Title + "|" + sheet.GetName();
            double left = page[5] * 1000 - Layout.Margin - Layout.BlockWidth;
            block.left = left;
            foreach (dynamic note in notes)
            {
                string text = Box.Flat(note.GetText());
                Box box = At(note.GetAnnotation().GetPosition() as double[], left) ?? At(Extent(note), left)
                    ?? Layout.Boxes.FirstOrDefault(candidate => candidate.Text == text && text != "");
                if (all && box != null && !Near(note, box)) box = null;
                if (box != null && !block.fields.Any(field => field.Box == box)) block.fields.Add(new Field { Box = box, Note = note, Text = text });
            }
            if (block.Text(Layout.NameText) == null || block.Text(Layout.ContactText) == null) return Nothing(OtherPage);

            try
            {
                dynamic view = document.GetFirstView().GetNextView();
                if (view != null) block.PartName = Path.GetFileNameWithoutExtension(view.GetReferencedModelName() ?? "");
            }
            catch (Exception) { }                               // no view yet
            return block;
        }

        // The box that starts at this place. The left side decides, because the height changes with the text size.
        static Box At(double[] at, double left)
        {
            if (at == null) return null;
            return Layout.Boxes.Where(box => Math.Abs(at[0] * 1000 - left - box.X) < 1.5)
                .OrderBy(box => Math.Abs(at[1] * 1000 - Layout.Margin - box.Y)).FirstOrDefault();
        }

        static bool Near(dynamic note, Box box)
        {
            double[] at = note.GetAnnotation().GetPosition() as double[];
            return at != null && Math.Abs(at[1] * 1000 - Layout.Margin - box.Y) < 5;
        }

        // How much room a text really takes, as SolidWorks measures it: left, bottom, 0, right, top, 0, in metres
        static double[] Extent(dynamic note)
        {
            try { double[] extent = note.GetExtent() as double[]; return extent != null && extent.Length >= 6 ? extent : null; }
            catch (Exception) { return null; }
        }

        public IEnumerable<KeyValuePair<string, string>> Texts()
        {
            return fields.Select(field => new KeyValuePair<string, string>(field.Box.Text, field.Text))
                .Concat(new KeyValuePair<string, string>[] { new KeyValuePair<string, string>("part name", PartName) });
        }

        public string Text(string box)
        {
            Field field = fields.FirstOrDefault(candidate => candidate.Box.Text == box);
            return field == null ? null : field.Text;
        }

        public bool Untouched { get { return Text(Layout.NameText) == Layout.NameText || Text(Layout.ContactText) == Layout.ContactText; } }

        // False while a command is open in SolidWorks, or while somebody edits the page itself
        public bool Idle()
        {
            try { if (!drawing.GetEditSheet()) return false; }
            catch (Exception) { }
            try { return String.IsNullOrEmpty(solidWorks.OpenPanel()); }
            catch (Exception) { return true; }
        }

        // Fills in the name and the contact if they are given, and makes everything fit
        public void Write(string name, string contact)
        {
            drawing.EditTemplate();
            try
            {
                foreach (Field field in fields)
                {
                    string text = field.Box.Text == Layout.NameText ? name : field.Box.Text == Layout.ContactText ? contact : null;
                    if (String.IsNullOrEmpty(text)) text = field.Text;
                    string lines = field.Box.Arrange(text), now = (field.Note.GetText() ?? "").Replace("\r", "").Trim();
                    if (text == "") continue;
                    if (now != lines)
                    {
                        field.Note.PropertyLinkedText = lines;
                        if (Box.Flat(field.Note.GetText()) != text) field.Note.SetText(lines);
                        field.Text = Box.Flat(field.Note.GetText());
                        if (field.Text != text) throw new Exception("SolidWorks did not take the text \"" + text + "\".");
                    }
                    Fit(field.Note, field.Box, lines);
                }
                FitPartName();
                if (name != null) PutDate();
                WriteDown();
            }
            finally { drawing.EditSheet(); }
            drawing.GraphicsRedraw2();
        }

        // A note that SolidWorks fills in by itself
        dynamic AutomaticNote(string property)
        {
            object[] notes = drawing.GetFirstView().GetNotes() as object[];
            if (notes != null)
                foreach (dynamic note in notes) if ((note.PropertyLinkedText ?? "").Contains(property)) return note;
            return null;
        }

        dynamic PartNameNote() { return Layout.PartName == null ? null : AutomaticNote("SW-File Name"); }

        // SolidWorks leaves the date empty in some drawings, and otherwise changes it every day. This puts in the day the
        // name goes in, once. After that the note isn't automatic any more, so it is never found again.
        void PutDate()
        {
            dynamic note = AutomaticNote("SW-Short Date");
            if (note == null) return;
            string today = DateTime.Today.ToString("dd-MM-yyyy", CultureInfo.InvariantCulture);
            note.PropertyLinkedText = today;
            if ((note.GetText() ?? "").Trim() != today) note.SetText(today);
        }

        // Keeps the measurements of the last drawing in a file, without the texts. Handy when something looks off.
        void WriteDown()
        {
            try
            {
                File.WriteAllLines(Files.Measured, fields.Select(field =>
                {
                    double[] at = field.Note.GetAnnotation().GetPosition() as double[], extent = Extent(field.Note);
                    return (string)(field.Box.Text + ": size " + field.Note.GetAnnotation().GetTextFormat(0).CharHeightInPts + ", letters " + field.Text.Length
                        + ", at " + (at == null ? "?" : String.Join(" ", at.Select(Millimetres).ToArray()))
                        + ", takes " + (extent == null ? "?" : String.Join(" ", extent.Select(Millimetres).ToArray())));
                }).ToArray());
            }
            catch (Exception) { }
        }

        static string Millimetres(double metres) { return (metres * 1000).ToString("0.00", CultureInfo.InvariantCulture); }

        public bool PartNameFits()
        {
            if (Layout.PartName == null || Layout.PartName.SizeFor(PartName) == Layout.PartName.Size) return true;
            dynamic note = PartNameNote();
            return note != null && (int)note.GetAnnotation().GetTextFormat(0).CharHeightInPts <= Layout.PartName.SizeFor(PartNameIn(note));
        }

        string PartNameIn(dynamic note)
        {
            string text = (note.GetText() ?? "").Trim();
            return text == "" || text.Contains("$PRP") ? PartName : text;
        }

        void FitPartName()
        {
            dynamic note = PartNameNote();
            if (note == null) return;
            Fit(note, Layout.PartName, PartNameIn(note));

            // This one is centred between its left and right line
            drawing.GraphicsRedraw2();
            double[] extent = Extent(note), at = note.GetAnnotation().GetPosition() as double[];
            if (extent == null || at == null || extent[3] <= extent[0]) return;
            double off = (left + Layout.PartName.X) / 1000 - (extent[0] + extent[3]) / 2;
            if (Math.Abs(off) > 0.0002 && Math.Abs(off) < 0.08) note.GetAnnotation().SetPosition2(at[0] + off, at[1], at[2]);
        }

        // Changes the text size and keeps the text vertically centred in its box
        void Fit(dynamic note, Box box, string text)
        {
            dynamic annotation = note.GetAnnotation();
            dynamic format = annotation.GetTextFormat(0);
            int size = box.SizeFor(text);
            if ((int)format.CharHeightInPts != size)
            {
                format.CharHeightInPts = size;
                annotation.SetTextFormat(0, false, format);
            }
            double[] at = annotation.GetPosition() as double[];
            double top = (Layout.Margin + box.TopFor(size, text.Split('\n').Length)) / 1000;
            if (at == null) return;
            if (Math.Abs(at[1] - top) > 0.00001) annotation.SetPosition2(at[0], top, at[2]);
            int lines = text.Split('\n').Length;
            if (size == box.Size && lines == 1) return;

            // That was calculated. Now correct it with what SolidWorks measures, unless that makes no sense.
            drawing.GraphicsRedraw2();
            double[] extent = Extent(note);
            if (extent == null) return;
            double wide = (extent[3] - extent[0]) * 1000, high = (extent[4] - extent[1]) * 1000, expected = box.Tall(size, lines);
            if (high < 0.6 * expected || high > 1.6 * expected) return;
            if (wide > box.Room + 0.3 && size > 5)
            {
                format.CharHeightInPts = Math.Max(5, (int)(size * box.Room / wide));
                annotation.SetTextFormat(0, false, format);
                drawing.GraphicsRedraw2();
                extent = Extent(note) ?? extent;
            }
            double off = Layout.Margin / 1000 + box.Middle / 1000 - (extent[1] + extent[4]) / 2;
            if (Math.Abs(off) > 0.0001 && Math.Abs(off) < 0.005) annotation.SetPosition2(at[0], top + off, at[2]);
        }

        // Makes SolidWorks list the templates for File > Make Drawing from Part, or not. Returns how it was set before.
        public static string AskForTemplates(bool ask)
        {
            dynamic solidWorks = Com.Wrap(RunningSolidWorks());
            if (solidWorks == null || Layout.AskForTemplate == 0) return "";
            bool always = solidWorks.GetUserPreferenceToggle(Layout.AskForTemplate);
            solidWorks.SetUserPreferenceToggle(Layout.AskForTemplate, !ask);
            return always ? "no" : "yes";
        }

        // Every running SolidWorks is in a list that Windows keeps, under a name that ends in its process number
        static object RunningSolidWorks()
        {
            if (Process.GetProcessesByName("SLDWORKS").Length == 0) return null;
            IRunningObjectTable table;
            IBindCtx context;
            IEnumMoniker all;
            if (GetRunningObjectTable(0, out table) == 0 && CreateBindCtx(0, out context) == 0)
            {
                table.EnumRunning(out all);
                IMoniker[] one = new IMoniker[1];
                object empty = null;
                while (all.Next(1, one, IntPtr.Zero) == 0)
                {
                    string name;
                    object found;
                    one[0].GetDisplayName(context, null, out name);
                    if (name != null && name.StartsWith("SolidWorks_PID_", StringComparison.OrdinalIgnoreCase) && table.GetObject(one[0], out found) == 0)
                    {
                        // Sometimes a second one still runs unseen. Take the one that has something open.
                        try { if (((dynamic)Com.Wrap(found)).ActiveDoc != null) return found; }
                        catch (Exception) { return found; }
                        empty = found;
                    }
                }
                if (empty != null) return empty;
            }
            for (int number = 33; number <= 70; number++)       // 33 is 2025, 34 is 2026, and so on
                try { return Marshal.GetActiveObject("SldWorks.Application." + number); }
                catch (COMException) { }
            return null;
        }

        [DllImport("ole32.dll")]
        static extern int GetRunningObjectTable(int reserved, out IRunningObjectTable table);

        [DllImport("ole32.dll")]
        static extern int CreateBindCtx(int reserved, out IBindCtx context);
    }

    // The program itself: the icon next to the clock, and a look at SolidWorks every two seconds
    class App : ApplicationContext
    {
        readonly Details details = new Details();
        readonly NotifyIcon tray = new NotifyIcon();
        readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
        readonly HashSet<string> asked = new HashSet<string>();                         // new drawings it already asked about
        readonly Dictionary<string, string> seen = new Dictionary<string, string>();    // the texts it already made fit
        readonly Dictionary<string, string> last = new Dictionary<string, string>();    // the texts at the previous look
        readonly ChoiceWindow window;
        string poppedUpFor;         // the drawing the window came up for by itself
        string waitingFor;          // the drawing that gets the name as soon as SolidWorks is free
        DetailsWindow editing;
        int ticks, tries, solidWorksProcess;

        public App(string wish)
        {
            window = new ChoiceWindow(details);
            window.Chosen += delegate { Put(); };
            window.WantsDetails += delegate { EditDetails(); };
            window.WantsUpdate += delegate { Updates.Check(details, window, tray, true); };
            window.WantsRemoval += delegate { Remove(); };

            tray.Icon = LoadIcon(SystemInformation.SmallIconSize);
            window.Icon = LoadIcon(SystemInformation.IconSize);
            tray.Text = "Rocket Team ED";
            tray.ContextMenuStrip = new ContextMenuStrip();
            tray.ContextMenuStrip.Items.Add("Name and contact for this drawing", null, delegate { Show(); });
            tray.ContextMenuStrip.Items.Add("My details", null, delegate { EditDetails(); });
            tray.ContextMenuStrip.Items.Add("Check for updates", null, delegate { Updates.Check(details, window, tray, true); });
            tray.ContextMenuStrip.Items.Add(new ToolStripSeparator());
            tray.ContextMenuStrip.Items.Add("Remove from this PC", null, delegate { Remove(); });
            tray.ContextMenuStrip.Items.Add("Close until I restart the PC", null, delegate { Quit(); });
            tray.MouseClick += delegate(object sender, MouseEventArgs click) { if (click.Button == MouseButtons.Left) Show(); };
            tray.BalloonTipClicked += delegate { Updates.Install(); };
            tray.Visible = true;

            IntPtr handle = window.Handle;      // so other threads can reach the window
            timer.Interval = 1000;
            timer.Tick += delegate { Tick(); };
            timer.Start();
            if (wish != "background") window.BeginInvoke((MethodInvoker)delegate { if (wish == "details" || details.Name == "") EditDetails(); else Show(); });
        }

        static Icon LoadIcon(Size size)
        {
            try { return new Icon(Files.Icon, size); }
            catch (Exception) { return SystemIcons.Application; }
        }

        void Tick()
        {
            timer.Stop();
            try
            {
                if (File.Exists(Files.Wish))
                {
                    string wish = File.ReadAllText(Files.Wish).Trim();
                    File.Delete(Files.Wish);
                    if (wish == "quit") { Quit(); return; }
                    if (wish == "details") EditDetails(); else Show();
                }
                ticks++;
                if (ticks % 2 == 0) Look();
                if (ticks % 3600 == 20) Updates.Check(details, window, tray, false);
            }
            catch (Exception problem) { Remember(problem); }    // SolidWorks was busy. The next look is in two seconds.
            timer.Start();
        }

        // SolidWorks only gets asked things while it is in front
        bool SolidWorksInFront()
        {
            int process;
            GetWindowThreadProcessId(GetForegroundWindow(), out process);
            Process solidWorks = Process.GetProcessesByName("SLDWORKS").FirstOrDefault(candidate => candidate.Id == process);
            if (solidWorks == null) return false;
            if (process != solidWorksProcess) { solidWorksProcess = process; asked.Clear(); seen.Clear(); last.Clear(); }
            return true;
        }

        [DllImport("user32.dll")]
        static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        static extern int GetWindowThreadProcessId(IntPtr window, out int process);

        void Look()
        {
            if (!SolidWorksInFront()) return;
            if (details.AskedBefore == "" && Layout.AskForTemplate != 0)
            {
                // Stays empty while SolidWorks is still starting. If this goes wrong, the rest has to work anyway.
                try { details.AskedBefore = TitleBlock.AskForTemplates(true); if (details.AskedBefore != "") details.Save(); }
                catch (Exception problem) { Remember(problem); }
            }
            TitleBlock block = TitleBlock.Current();
            if (block != null)
            {
                if (waitingFor == block.Key) { if (block.Idle()) FillIn(block); }
                else if (block.Untouched && !asked.Contains(block.Key))
                {
                    asked.Add(block.Key);
                    Show();
                    poppedUpFor = block.Key;
                }
                else
                {
                    // Somebody typed their name straight into the title block instead: the window isn't needed any more
                    if (window.Visible && poppedUpFor == block.Key && block.Text(Layout.NameText) != Layout.NameText && block.Idle()) window.Hide();
                    FitChanges(block);
                }
            }
            block = null;
            GC.Collect();       // lets go of everything that belongs to SolidWorks
        }

        // Somebody typed something else in the title block: make it fit, once they are done typing
        void FitChanges(TitleBlock block)
        {
            bool changed = false, stillTyping = false;
            foreach (KeyValuePair<string, string> text in block.Texts())
            {
                string key = block.Key + "|" + text.Key, before;
                if (!seen.TryGetValue(key, out before))
                {
                    seen[key] = text.Value;
                    if (text.Key == "part name" && !block.PartNameFits()) changed = true;
                }
                else if (before != text.Value)
                {
                    changed = true;
                    string previous;
                    if (!last.TryGetValue(key, out previous) || previous != text.Value) stillTyping = true;
                }
                last[key] = text.Value;
            }
            if (changed && !stillTyping && block.Idle()) Write(block, null, null);
        }

        void Wait(TitleBlock block) { waitingFor = block.Key; tries = 0; }

        // The drawing that was waiting. SolidWorks can still be busy, so this gets three tries.
        void FillIn(TitleBlock block)
        {
            try
            {
                Write(block, details.ChosenName(), details.ChosenContact());
                waitingFor = null;
            }
            catch (Exception problem)
            {
                Remember(problem);
                if (++tries < 3) return;
                waitingFor = null;
                window.Open();
                window.Say(NotTaken, true);
            }
        }

        const string NotTaken = "SolidWorks didn't take it. Finish what is open there and try again.";

        void Write(TitleBlock block, string name, string contact)
        {
            foreach (KeyValuePair<string, string> text in block.Texts()) seen[block.Key + "|" + text.Key] = text.Value;    // never tries the same thing twice
            block.Write(name, contact);
            foreach (KeyValuePair<string, string> text in block.Texts()) seen[block.Key + "|" + text.Key] = last[block.Key + "|" + text.Key] = text.Value;
        }

        void Show()
        {
            if (details.Name == "") { EditDetails(); if (details.Name == "") return; }
            window.Open();
        }

        // The button in the window
        void Put()
        {
            try
            {
                TitleBlock block = TitleBlock.Current();
                if (block == null) { window.Say(TitleBlock.Problem, true); return; }
                asked.Add(block.Key);
                if (block.Idle()) { Write(block, details.ChosenName(), details.ChosenContact()); waitingFor = null; }
                else Wait(block);       // goes in as soon as the open command is finished
                window.Hide();
            }
            catch (Exception problem)
            {
                Remember(problem);
                window.Say(NotTaken, true);
            }
        }

        void EditDetails()
        {
            if (editing != null) { editing.Activate(); return; }
            using (editing = new DetailsWindow(details))
            {
                editing.Icon = window.Icon;
                bool saved = editing.ShowDialog() == DialogResult.OK;
                editing = null;
                if (saved) window.Fill();
            }
        }

        void Remove()
        {
            DialogResult answer = MessageBox.Show("Remove the Rocket Team ED pages, this window and your details from this PC?\n\nDrawings you have already made stay as they are.",
                "Rocket Team ED", MessageBoxButtons.OKCancel, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
            if (answer != DialogResult.OK) return;
            if (details.AskedBefore == "no") try { TitleBlock.AskForTemplates(false); } catch (Exception problem) { Remember(problem); }
            Files.PowerShell("-File \"" + Files.Remove + "\" -Yes");
            Quit();
        }

        void Quit()
        {
            timer.Stop();
            tray.Visible = false;
            Environment.Exit(0);    // also when the details window is still open
        }

        static void Remember(Exception problem)
        {
            try { File.WriteAllText(Files.Errors, DateTime.Now + Environment.NewLine + problem); }
            catch (IOException) { }
        }
    }

    // Looks on GitHub for a newer version. Every change that is uploaded there counts as one.
    static class Updates
    {
        public static void Check(Details details, Form window, NotifyIcon tray, bool askedFor)
        {
            string today = DateTime.Today.ToString("yyyy-MM-dd");
            string installed = File.Exists(Files.Version) ? File.ReadAllText(Files.Version).Trim() : "";
            if (!askedFor && (details.LastCheck == today || installed == "")) return;
            ThreadPool.QueueUserWorkItem(delegate
            {
                string newest = "";
                try
                {
                    // The address git itself uses. GitHub's other one only answers a whole campus network 60 times an hour.
                    using (WebClient web = new WebClient())
                    {
                        web.Headers["User-Agent"] = "RocketTeamED";
                        string answer = web.DownloadString("https://github.com/" + Layout.Repository + "/info/refs?service=git-upload-pack");
                        newest = Regex.Match(answer, "([0-9a-f]{40}) HEAD").Groups[1].Value;
                    }
                }
                catch (WebException) { }
                window.BeginInvoke((MethodInvoker)delegate { Tell(details, tray, askedFor, installed, newest, today); });
            });
        }

        static void Tell(Details details, NotifyIcon tray, bool askedFor, string installed, string newest, string today)
        {
            if (newest.Length != 40)
            {
                if (askedFor) MessageBox.Show("Could not reach GitHub. Check your internet connection and try again.", "Rocket Team ED");
                return;
            }
            details.LastCheck = today;
            details.Save();
            if (newest == installed)
            {
                if (askedFor) MessageBox.Show("You have the newest version.", "Rocket Team ED");
            }
            else if (!askedFor) tray.ShowBalloonTip(10000, "Rocket Team ED", "There is a new version. Click here to install it.", ToolTipIcon.Info);
            else if (MessageBox.Show("There is a new version. Install it now?\n\nYour details stay as they are.", "Rocket Team ED", MessageBoxButtons.OKCancel) == DialogResult.OK) Install();
        }

        public static void Install()
        {
            Files.PowerShell("-Command \"& '" + Files.Online.Replace("'", "''") + "'; Read-Host '  Press Enter to close this window'\"");
        }
    }

    // Shared looks
    class RocketWindow : Form
    {
        protected readonly TableLayoutPanel Rows = new TableLayoutPanel();
        protected static readonly Color Quiet = Color.FromArgb(95, 99, 104);
        static readonly Font face = new Font("Segoe UI", 9.75f);

        protected RocketWindow(string title)
        {
            Text = title;
            Font = face;
            BackColor = Color.White;
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoSize = true;
            AutoSizeMode = AutoSizeMode.GrowAndShrink;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            MinimizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            TopMost = true;
            Rows.AutoSize = true;
            Rows.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            Rows.ColumnCount = 1;
            Rows.Padding = new Padding(20, 16, 20, 16);
            Controls.Add(Rows);
        }

        // A width in letters, so it is right on every screen
        protected static int Letters(int count) { return TextRenderer.MeasureText(new string('n', count), face).Width; }

        protected Label Heading(string text)
        {
            return new Label { Text = text, AutoSize = true, Font = new Font(Font, FontStyle.Bold), Margin = new Padding(0, 12, 0, 4) };
        }

        protected Button Button(string text, bool main)
        {
            Button button = new Button { Text = text, AutoSize = true, Padding = new Padding(10, 4, 10, 4), Margin = new Padding(0, 0, 8, 0), FlatStyle = FlatStyle.Flat };
            button.BackColor = main ? Color.FromArgb(20, 20, 20) : Color.White;
            button.ForeColor = main ? Color.White : Color.Black;
            button.FlatAppearance.BorderColor = main ? button.BackColor : Color.FromArgb(200, 200, 200);
            return button;
        }

        protected static FlowLayoutPanel Line(params Control[] controls)
        {
            FlowLayoutPanel line = new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, WrapContents = false, Margin = new Padding(0) };
            line.Controls.AddRange(controls);
            return line;
        }
    }

    // Which name and which contact go in this drawing
    class ChoiceWindow : RocketWindow
    {
        readonly Details details;
        readonly FlowLayoutPanel names = Column(), contacts = Column();
        readonly TextBox other = new TextBox { Width = Letters(24), Margin = new Padding(4, 0, 0, 0) };
        readonly RadioButton otherChoice = new RadioButton { Text = "Something else:", AutoSize = true, Tag = "other", Margin = new Padding(0, 3, 0, 0) };
        readonly Label message = new Label { AutoSize = true, Margin = new Padding(0, 8, 0, 0), Visible = false };

        public event EventHandler Chosen, WantsDetails, WantsUpdate, WantsRemoval;

        public ChoiceWindow(Details details) : base("Rocket Team ED")
        {
            this.details = details;
            Button put = Button("Put it in the drawing", true), close = Button("Not now", false);
            put.Click += delegate { Keep(); if (Chosen != null) Chosen(this, EventArgs.Empty); };
            close.Click += delegate { Hide(); };
            other.TextChanged += delegate { if (other.Text != "") otherChoice.Checked = true; };
            otherChoice.CheckedChanged += delegate { if (otherChoice.Checked) foreach (RadioButton choice in names.Controls.OfType<RadioButton>()) choice.Checked = false; };

            Label first = Heading("Name");
            first.Margin = new Padding(0, 0, 0, 4);
            Rows.Controls.Add(first);
            Rows.Controls.Add(names);
            Rows.Controls.Add(Line(otherChoice, other));
            Rows.Controls.Add(Heading("Contact"));
            Rows.Controls.Add(contacts);
            Rows.Controls.Add(message);
            FlowLayoutPanel buttons = Line(put, close);
            buttons.Margin = new Padding(0, 14, 0, 0);
            Rows.Controls.Add(buttons);
            FlowLayoutPanel links = Line(Link("My details", () => WantsDetails), Link("Check for updates", () => WantsUpdate), Link("Remove from this PC", () => WantsRemoval));
            links.Margin = new Padding(0, 14, 0, 0);
            Rows.Controls.Add(links);
            AcceptButton = put;
            CancelButton = close;
            Fill();
        }

        static FlowLayoutPanel Column()
        {
            return new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, FlowDirection = FlowDirection.TopDown, WrapContents = false, Margin = new Padding(0) };
        }

        LinkLabel Link(string text, Func<EventHandler> target)
        {
            LinkLabel link = new LinkLabel { Text = text, AutoSize = true, Margin = new Padding(0, 0, 14, 0), LinkColor = Quiet, ActiveLinkColor = Color.Black };
            link.LinkClicked += delegate { EventHandler handler = target(); if (handler != null) handler(this, EventArgs.Empty); };
            return link;
        }

        // Lists the choices again, after the details changed
        public void Fill()
        {
            names.Controls.Clear();
            contacts.Controls.Clear();
            foreach (string[] name in details.Names())
            {
                RadioButton choice = new RadioButton { Text = name[1] + "   (" + name[2] + ")", Tag = name[0], AutoSize = true, UseMnemonic = false, Checked = name[0] == details.NameChoice };
                choice.CheckedChanged += delegate { if (choice.Checked) otherChoice.Checked = false; };
                names.Controls.Add(choice);
            }
            other.Text = details.OtherName;
            otherChoice.Checked = details.NameChoice == "other";
            RadioButton firstName = names.Controls.OfType<RadioButton>().FirstOrDefault();
            if (!otherChoice.Checked && firstName != null && !names.Controls.OfType<RadioButton>().Any(choice => choice.Checked)) firstName.Checked = true;

            foreach (string[] contact in details.Contacts())
                contacts.Controls.Add(new RadioButton { Text = contact[0] == "none" ? contact[2] : contact[1] + "   (" + contact[2] + ")", Tag = contact[0], AutoSize = true, UseMnemonic = false, Checked = contact[0] == details.ContactChoice });
            if (!contacts.Controls.OfType<RadioButton>().Any(choice => choice.Checked)) ((RadioButton)contacts.Controls[0]).Checked = true;
        }

        void Keep()
        {
            details.OtherName = other.Text.Trim();
            RadioButton name = names.Controls.OfType<RadioButton>().FirstOrDefault(choice => choice.Checked);
            details.NameChoice = otherChoice.Checked && details.OtherName != "" ? "other" : name != null ? (string)name.Tag : "full";
            details.ContactChoice = (string)contacts.Controls.OfType<RadioButton>().First(choice => choice.Checked).Tag;
            details.Save();
        }

        public void Open()
        {
            message.Visible = false;
            Fill();
            base.Show();
            Activate();
        }

        public void Say(string text, bool problem)
        {
            message.Text = text;
            message.ForeColor = problem ? Color.FromArgb(180, 30, 30) : Quiet;
            message.Visible = true;
        }

        // The cross only hides the window. The icon next to the clock brings it back.
        protected override void OnFormClosing(FormClosingEventArgs closing)
        {
            if (closing.CloseReason == CloseReason.UserClosing) { closing.Cancel = true; Hide(); }
            base.OnFormClosing(closing);
        }
    }

    // The person's own details
    class DetailsWindow : RocketWindow
    {
        public DetailsWindow(Details details) : base("Rocket Team ED: my details")
        {
            TextBox name = Box(details.Name), first = Box(details.FirstName), initials = Box(details.Initials), phone = Box(details.Phone), email = Box(details.Email);
            Add("Full name", name);
            Add("First name", first);
            Add("Initials or display name", initials);
            Add("Phone", phone);
            Add("Email", email);
            Label note = new Label { Text = "This stays on your PC. You can edit it later under My details.", AutoSize = true, ForeColor = Quiet, Margin = new Padding(0, 10, 0, 0) };
            Rows.Controls.Add(note);
            // Typing the full name fills in the other two, until somebody changes those by hand
            string before = details.Name;
            name.TextChanged += delegate
            {
                string now = Clean(name.Text);
                if (first.Text == Details.FirstOf(before)) first.Text = Details.FirstOf(now);
                if (initials.Text == Details.InitialsOf(before)) initials.Text = Details.InitialsOf(now);
                before = now;
            };
            Button save = Button("Save", true), cancel = Button("Cancel", false);
            save.Click += delegate
            {
                if (name.Text.Trim() == "") { note.Text = "Please fill in your name."; note.ForeColor = Color.FromArgb(180, 30, 30); name.Focus(); return; }
                details.Name = Clean(name.Text);
                details.FirstName = Clean(first.Text);
                details.Initials = Clean(initials.Text);
                details.Phone = Clean(phone.Text);
                details.Email = Clean(email.Text);
                details.Save();
                DialogResult = DialogResult.OK;
            };
            cancel.Click += delegate { DialogResult = DialogResult.Cancel; };
            FlowLayoutPanel buttons = Line(save, cancel);
            buttons.Margin = new Padding(0, 14, 0, 0);
            Rows.Controls.Add(buttons);
            AcceptButton = save;
            CancelButton = cancel;
        }

        static TextBox Box(string text) { return new TextBox { Text = text, Width = Letters(38), Margin = new Padding(0, 0, 0, 4) }; }

        void Add(string label, TextBox box)
        {
            Label heading = Heading(label);
            heading.Margin = new Padding(0, Rows.Controls.Count == 0 ? 0 : 8, 0, 3);
            Rows.Controls.Add(heading);
            Rows.Controls.Add(box);
        }

        // One line, single spaces, and none of the characters that mean something special in a SolidWorks note
        static string Clean(string text)
        {
            string kept = new string(text.Where(letter => !Char.IsControl(letter) && "<>$|".IndexOf(letter) < 0).ToArray());
            return String.Join(" ", kept.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries));
        }
    }
}
