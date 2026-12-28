using System;
using System.Collections.Generic;
using System.Linq;
using BluePrinceArchipelago.Archipelago;
using BluePrinceArchipelago.Rooms;

static class Program
{
    static void Main()
    {
        var pending = new PendingLocationChecks();
        Assert(pending.Add(20), "first check queues");
        Assert(!pending.Add(20), "duplicate check does not queue twice");
        pending.Restore(new long[] { 10, 20, 30 });
        Assert(pending.Snapshot().SequenceEqual(new long[] { 10, 20, 30 }), "restored checks are unique and ordered");
        Assert(pending.Confirm(new long[] { 20, 99 }), "only known queued checks are acknowledged");
        Assert(!pending.Confirm(new long[] { 20 }), "repeat acknowledgement is harmless");
        Assert(pending.Snapshot().SequenceEqual(new long[] { 10, 30 }), "unconfirmed checks remain queued");
        pending.Clear();
        Assert(pending.Snapshot().Length == 0, "reset clears queued checks");

        NameTranslations.Load(
            new Dictionary<string, string> { ["Snapped Stick"] = "BROKEN LEVER", ["Item Cache"] = "Cursed Coffers" },
            new Dictionary<string, string> { ["First Draft - Garage"] = "Visit Side Job", ["Cursed Coffers"] = "Cursed Location" });
        Assert(NameTranslations.Item("Snapped Stick") == "BROKEN LEVER", "received item maps back to game name");
        Assert(NameTranslations.PublicItem("BROKEN LEVER") == "Snapped Stick", "tracker item maps to public name");
        Assert(NameTranslations.Display("BROKEN LEVER") == "Snapped Stick", "tracker description uses public item");
        Assert(NameTranslations.Display("First Draft - Garage") == "Visit Side Job", "tracker description uses public location");
        Assert(NameTranslations.Display("No Translation") == "No Translation", "unchanged names are preserved");
        Assert(NameTranslations.Display("Cursed Coffers", "Cursed Coffers") == "Cursed Location", "same-name location takes precedence for location display");
        Assert(NameTranslations.Display("Cursed Coffers", "First Pickup - Cursed Coffers") == "Item Cache", "same-name item takes precedence for item display");

        NameTranslations.Load(null, null);
        Assert(NameTranslations.Display("BROKEN LEVER") == "BROKEN LEVER", "old servers without translations are supported");

        Assert(RoomDirectoryState.NeedsRecord(false, null), "missing room records must be added");
        Assert(RoomDirectoryState.NeedsRecord(true, null), "null room records must be initialized");
        Assert(RoomDirectoryState.NeedsRecord(true, 0), "zero room records must be initialized");
        Assert(!RoomDirectoryState.NeedsRecord(true, 1), "drafted room records must be preserved");
        Assert(!RoomDirectoryState.NeedsRecord(true, 4), "existing room draft counts must be preserved");
        Console.WriteLine("Pending location, translation, and Directory tests passed.");
    }

    static void Assert(bool condition, string message)
    {
        if (!condition) throw new Exception(message);
    }
}
