using System.Collections.Generic;
using BluePrinceArchipelago.Models;

namespace BluePrinceArchipelago.Archipelago;

internal static class NameTranslations
{
    private static Dictionary<string, string> _items = new();
    private static Dictionary<string, string> _locations = new();
    private static Dictionary<string, string> _publicLocations = new();

    public static void Load(SlotData data)
    {
        _items = data?.ItemNameTranslations ?? new();
        _locations = data?.LocationNameTranslations ?? new();
        _publicLocations = new();
        foreach (var pair in _locations)
            _publicLocations[pair.Value] = pair.Key;
    }

    public static string Item(string name) => name != null && _items.TryGetValue(name, out var original) ? original : name;

    public static string Location(string name) => name != null && _locations.TryGetValue(name, out var publicName) ? publicName : name;

    public static string OriginalLocation(string name) => name != null && _publicLocations.TryGetValue(name, out var original) ? original : name;
}
