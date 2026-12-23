<script lang="ts">
import { Clock } from "#lib/admin/clock.ts";
import { jobsProgress, type Live } from "#lib/admin/live.ts";
import { relative } from "#lib/admin/words.ts";
import ScanProgress from "#lib/components/admin/ScanProgress.svelte";
import { Progress } from "#lib/components/ui/progress/index.ts";
import { vocabulary } from "#lib/vocabulary.ts";

// What the server is doing now, as the admin stream tells it: scans with their
// progress, scheduled tasks and when they started, and jobs by kind, each with
// how far its backlog has got, as Plex's activity panel does (a scan can queue
// thousands).
let { live, libraries }: { live: Live; libraries: Map<string, string> } =
	$props();

const clock = new Clock();
// A backlog with no job running is only queued (waiting for its window, say),
// so it has no line.
const jobs = $derived(
	[...new Set(live.jobs.map((j) => j.kind))].map((kind) => ({
		kind,
		...jobsProgress(live, [kind]),
	})),
);

const words = vocabulary();
</script>

{#each live.scans as scan (scan.library_id)}
	{const name = $derived(libraries.get(scan.library_id) ?? "a library")}
	<div class="grid gap-1" role="status">
		<p class="text-ink text-sm font-semibold">Scanning {name}</p>
		<ScanProgress {scan} {name} />
	</div>
{/each}
{#if live.tasks.length}
	<ul class="grid gap-1 text-sm" aria-label="Scheduled tasks running">
		{#each live.tasks as task (task.key)}
			<li class="flex justify-between gap-4">
				<span class="text-ink">{words.tasks[task.key].name}</span>
				<span class="text-ink-3">
					started {relative(task.started_at, clock.now)}
				</span>
			</li>
		{/each}
	</ul>
{/if}
{#if jobs.length}
	<ul class="grid gap-3 text-sm" aria-label="Jobs running">
		{#each jobs as job (job.kind)}
			{const name = $derived(words.jobs[job.kind])}
			{const said = $derived(
				`${job.done.toLocaleString()} of ${job.total.toLocaleString()}`,
			)}
			<li class="grid gap-1.5">
				<p class="flex justify-between gap-4">
					<span class="text-ink">{name}</span>
					<span class="text-ink-3 tabular-nums">
						{job.total ? said : `${job.running} running`}
					</span>
				</p>
				{#if job.total}
					<Progress
						value={job.done}
						max={job.total}
						aria-label="{name}: {said}"
					/>
				{/if}
			</li>
		{/each}
	</ul>
{/if}
{#if !live.scans.length && !live.tasks.length && !jobs.length}
	<p class="text-ink-3 text-sm">
		{live.ready
			? "No scans, tasks or jobs are running."
			: "Waiting for live updates…"}
	</p>
{/if}
