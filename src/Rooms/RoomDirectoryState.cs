namespace BluePrinceArchipelago.Rooms;

internal static class RoomDirectoryState
{
    public static bool NeedsRecord(bool exists, int? value) => !exists || value == null || value == 0;
}
