# Bringing a 29k-triangle hair down to Roblox's 4k accessory limit (saved 2026-12-01)

- Source: https://www.tiktok.com/@mtmtone/video/7711062310155980046 (mtmtone; posted 2026-11-22; 43 s, narrated; Blender curve hair for a UGC "Spiky Messy Emo Ponytail Hair").
- Steps as narrated: 28,912 tris. The curve strands' Resolution Preview U went from 12 to 3, which removed about 22,000 (to 6,664). Fifteen strands that gapped at 3 went back to 4 (over 7,000). The other gaps were fixed by hand. Hidden faces inside the hair were deleted, giving just over 5,000. Decimate took off the last thousand, lighter on tips and outlines, "since most of the quality you see is around the edges"; it stopped at 4,001 and was nudged to 3,999, keeping 97% of the outline.
- For us: (1) on curve or strand meshes, cut curve resolution first; it is the biggest lever. (2) Delete what the camera never sees before you decimate. (3) Decimate the inside harder than the silhouette. These steps fit the archived Xianxia dragon hair and any Pixel Depth UGC or pet accessory under a hard budget (our bone meshes stay under 20,000).
- Frames: `hair_28912.jpg`, `hair_4001.jpg`.
