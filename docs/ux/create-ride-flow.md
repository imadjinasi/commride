# Create Ride flow (4 steps)

Accepted 17 October 2026 after device feedback that creating a Ride had
"too many steps" and an unclear order. Replaces the single form that only
saved a Draft and left route, invitations and Briefing to separate screens.

| Step | Screen copy | What happens |
| --- | --- | --- |
| 1 · Info | Nama Ride, Waktu berangkat, Catatan | "Lanjut ke rute" creates the Ride as a **Draft** so later steps can attach to it. |
| 2 · Rute | Atur rute di peta | Opens the existing route planner (Motor mode by default). The summary shows origin → destination, distance/duration and stop count. "Atur nanti" skips. |
| 3 · Peserta | Centang anggota Club | Lists active Club members (excluding the creator, who is Leader). Each ticked member gets a role: Rider (default), Navigator or Sweeper. Invitations are sent on "Undang N & lanjut". |
| 4 · Terbitkan | Pesan briefing untuk Rider | "Terbitkan Ride" publishes the Briefing for the saved route, then publishes the Ride. Disabled until a route exists; "Simpan draf" closes and keeps the Draft. |

Rules:

- Leaving at any step keeps the Draft; it is completed from Ride detail.
- Step 1 cannot be edited after the Draft exists (no Ride update endpoint yet).
- A Ride is never published without a saved route and a Briefing from this flow.
- Member listing needs an active Club membership (`GET /v1/clubs/:id/members`);
  when unavailable, step 3 says invitations can be sent later from Ride detail.
