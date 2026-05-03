// Default landing for authenticated users. Mapbox canvas + property list sheet.
// Mapbox integration lands in Week 2 — this is a placeholder shell.
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

export default async function MapPage() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  if (!user) redirect("/login");

  return (
    <main className="flex min-h-screen flex-col">
      <header className="flex items-center justify-between border-b p-4">
        <h1 className="text-xl font-semibold">Watch-a-Block</h1>
        <span className="text-sm text-gray-500">{user.email}</span>
      </header>
      <div className="grid flex-1 grid-cols-1 md:grid-cols-[280px_1fr]">
        <aside className="border-r p-4">
          <h2 className="text-sm font-medium uppercase tracking-wide text-gray-500">
            Properties
          </h2>
          <p className="mt-2 text-sm text-gray-400">
            Property list lands in Week 2.
          </p>
        </aside>
        <section className="bg-gray-50 p-4">
          <p className="text-sm text-gray-400">Mapbox canvas — Week 2.</p>
        </section>
      </div>
    </main>
  );
}
