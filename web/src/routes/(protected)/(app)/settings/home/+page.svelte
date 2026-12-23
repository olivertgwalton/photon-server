<script lang="ts">
import ArrowDownIcon from "@lucide/svelte/icons/arrow-down";
import ArrowUpIcon from "@lucide/svelte/icons/arrow-up";
import GripIcon from "@lucide/svelte/icons/grip-vertical";
import type { Attachment } from "svelte/attachments";
import { toast } from "svelte-sonner";
import { client } from "#lib/api/client.ts";
import { problemMessage } from "#lib/api/problem.ts";
import type { components } from "#lib/api/schema.d.ts";
import { cardSize, chooseCardSize } from "#lib/cardsize.svelte.ts";
import Choice from "#lib/components/Choice.svelte";
import PageHeader from "#lib/components/PageHeader.svelte";
import { Button } from "#lib/components/ui/button/index.ts";
import * as Card from "#lib/components/ui/card/index.ts";
import * as Field from "#lib/components/ui/field/index.ts";
import { Switch } from "#lib/components/ui/switch/index.ts";
import type { CardSize } from "#lib/grid.ts";
import { homeRows } from "#lib/home.ts";
import { reorder } from "#lib/reorder.svelte.ts";
import { moved } from "#lib/rows.ts";
import { keepShowcase, readShowcase } from "#lib/showcase.ts";
import { vocabulary } from "#lib/vocabulary.ts";
import { refreshAll } from "$app/navigation";

type Section = components["schemas"]["HomeSection"];
type CardArt = components["schemas"]["CardArt"];
type SpoilerMode = components["schemas"]["SpoilerMode"];

let { data } = $props();
const words = vocabulary();
// Each change answers the home as kept, until a load gives it afresh.
let home = $derived(data.prefs.home);
let art = $derived(data.prefs.card_art);
let spoilers = $derived(data.prefs.episode_spoilers);
// Said to a screen reader as a row moves, since the list redraws under focus.
let said = $state("");

// What the server last kept, to go back to where a save fails.
let kept = $derived(data.prefs.home);
let keptArt = $derived(data.prefs.card_art);
let keptSpoilers = $derived(data.prefs.episode_spoilers);
// Each save is sent once the one before is answered, so the server keeps the
// last order drawn; only the answer to that last one is drawn.
let sending = Promise.resolve();

function save(next: Section[], message: string) {
	home = next;
	const send = async () => {
		const { data: saved, error } = await client().PATCH(
			"/api/v1/profile/preferences",
			{
				body: {
					home: next.map(({ row, visibility }) => ({ row, visibility })),
				},
			},
		);
		if (saved) kept = saved.home;
		if (home !== next) return;
		if (error) {
			home = kept;
			toast.error(problemMessage(error));
			return;
		}
		home = saved.home;
		said = message;
	};
	sending = sending.then(send, send);
}

function move(from: number, to: number) {
	if (to < 0 || to >= home.length || to === from) return;
	const name = words.rows[home[from].row];
	save(moved(home, from, to), `${name} moved to ${to + 1} of ${home.length}.`);
}

function show(i: number, shown: boolean) {
	const name = words.rows[home[i].row];
	save(
		home.with(i, { ...home[i], visibility: shown ? "shown" : "hidden" }),
		`${name} ${shown ? "shown" : "hidden"}.`,
	);
}

const drag = reorder(move);

// What the rows about where the reader is draw a card by: the server answers
// those rows' cards with the picture chosen, so nothing here draws it twice.
const artOptions: { value: CardArt; label: string }[] = [
	{ value: "still", label: "Stills" },
	{ value: "backdrop", label: "Backdrops" },
	{ value: "landscape", label: "Title art" },
];

// On the same queue as the order: a change is sent once the one before is
// answered, since the server keeps a change against the preferences as it
// reads them, and two at once would each drop the other's.
function picture(chosen: CardArt) {
	art = chosen;
	const send = async () => {
		const { data: saved, error } = await client().PATCH(
			"/api/v1/profile/preferences",
			{ body: { card_art: chosen } },
		);
		if (saved) keptArt = saved.card_art;
		if (art !== chosen) return;
		if (error) {
			art = keptArt;
			toast.error(problemMessage(error));
			return;
		}
		art = saved.card_art;
		toast.success("Saved for every device.");
	};
	sending = sending.then(send, send);
}

// On the same queue too. Every card draws by it, so the pages are loaded
// afresh once it is kept.
function hide(chosen: SpoilerMode) {
	spoilers = chosen;
	const send = async () => {
		const { data: saved, error } = await client().PATCH(
			"/api/v1/profile/preferences",
			{ body: { episode_spoilers: chosen } },
		);
		if (saved) keptSpoilers = saved.episode_spoilers;
		if (spoilers !== chosen) return;
		if (error) {
			spoilers = keptSpoilers;
			toast.error(problemMessage(error));
			return;
		}
		toast.success("Saved for every device.");
		await refreshAll();
	};
	sending = sending.then(send, send);
}

const sizeOptions: { value: CardSize; label: string }[] = [
	{ value: "compact", label: "Compact" },
	{ value: "standard", label: "Standard" },
	{ value: "large", label: "Large" },
];

function size(chosen: CardSize) {
	chooseCardSize(chosen);
	toast.success("Saved for this browser.");
}
// Kept in this browser, as the apps keep it on each device.
let showcase = $state(readShowcase());
function choose(next: typeof showcase) {
	showcase = next;
	keepShowcase(next);
	toast.success("Saved for this browser.");
}
// Curated, or any row Home draws, as it is arranged above.
const curated = "";
const showcaseOptions = $derived([
	{ value: curated, label: "Curated" },
	...homeRows(home, data.libraries).map((r) => ({
		value: r.key,
		label:
			(r.library
				? words.library_rows[r.kind]?.replace("{library}", r.library.name)
				: words.rows[r.kind]) ?? r.kind,
	})),
]);

type Way = "up" | "down";

// A keyed row is moved in the page, which takes focus from its arrow: it is
// given back, or to the other arrow where this one has reached the end.
let focus = $state.raw<{ row: Section["row"]; way: Way }>();

function step(i: number, by: number) {
	const row = home[i].row;
	const to = i + by;
	move(i, to);
	if (by < 0) focus = { row, way: to === 0 ? "down" : "up" };
	else focus = { row, way: to === home.length - 1 ? "up" : "down" };
}

function arrow(row: Section["row"], way: Way): Attachment<HTMLElement> {
	return (button) => {
		if (focus?.row !== row || focus.way !== way) return;
		button.focus();
		focus = undefined;
	};
}
</script>

<PageHeader
	title="Home"
	description="The rows on your home page, on every device, in the order you put them. Drag a row, or move it with its arrows; a hidden row is not drawn."
/>

<Card.Root class="max-w-2xl">
	<Card.Content>
		<ol class="grid gap-2" aria-label="Home rows">
			{#each home as section, i (section.row)}
				{const name = $derived(words.rows[section.row])}
				<li
					{@attach drag.row(i)}
					class={[
						"bg-ground border-line flex items-center gap-3 rounded-lg border px-3 py-2",
						drag.dragging === i && "opacity-50",
					]}
				>
					<GripIcon
						class="text-ink-3 size-4 shrink-0 cursor-grab"
						aria-hidden="true"
					/>
					<span
						class={[
							"min-w-0 flex-1 truncate text-sm font-semibold",
							section.visibility === "hidden" && "text-ink-3",
						]}
					>
						{name}
					</span>
					<Button
						variant="ghost"
						size="icon"
						aria-label="Move {name} up"
						disabled={i === 0}
						onclick={() => step(i, -1)}
						{@attach arrow(section.row, "up")}
					>
						<ArrowUpIcon />
					</Button>
					<Button
						variant="ghost"
						size="icon"
						aria-label="Move {name} down"
						disabled={i === home.length - 1}
						onclick={() => step(i, 1)}
						{@attach arrow(section.row, "down")}
					>
						<ArrowDownIcon />
					</Button>
					<Switch
						aria-label="Show {name}"
						checked={section.visibility === "shown"}
						onCheckedChange={(v) => show(i, v)}
					/>
				</li>
			{/each}
		</ol>
		<p class="sr-only" aria-live="polite">{said}</p>
	</Card.Content>
</Card.Root>

<Card.Root class="mt-6 max-w-2xl">
	<Card.Content>
		<Field.Field>
			<Field.Label for="card-size">Card size</Field.Label>
			<Choice
				id="card-size"
				options={sizeOptions}
				value={cardSize()}
				onchange={size}
				class="w-full sm:w-72"
			/>
			<Field.Description>
				How large cards are drawn in this browser, on Home's rows and every page
				of titles. On a phone, Standard fits three posters across.
			</Field.Description>
		</Field.Field>
		<Field.Separator />
		<Field.Field>
			<Field.Label for="card-art">Row pictures</Field.Label>
			<Choice
				id="card-art"
				options={artOptions}
				value={art}
				onchange={picture}
				class="w-full sm:w-72"
			/>
			<Field.Description>
				What Continue Watching and Next Up draw a card by. A film uses its own;
				an episode uses its own still, or its show's backdrop or title art.
			</Field.Description>
		</Field.Field>
		<Field.Separator />
		<Field.Field orientation="horizontal">
			<Switch
				id="spoilers"
				checked={spoilers === "hide"}
				onCheckedChange={(v) => hide(v ? "hide" : "show")}
			/>
			<Field.Content>
				<Field.Label for="spoilers">Hide episode spoilers</Field.Label>
				<Field.Description>
					Blurs the picture of an episode you have not started, on every device.
					One you are part way through is not blurred.
				</Field.Description>
			</Field.Content>
		</Field.Field>
	</Card.Content>
</Card.Root>

<Card.Root class="mt-6 max-w-2xl">
	<Card.Content>
		<Field.Field orientation="horizontal">
			<Switch
				id="showcase"
				checked={showcase.visibility === "shown"}
				onCheckedChange={(v) =>
					choose({ ...showcase, visibility: v ? "shown" : "hidden" })}
			/>
			<Field.Content>
				<Field.Label for="showcase">Showcase</Field.Label>
				<Field.Description>
					A title drawn large at the top of Home, in this browser.
				</Field.Description>
			</Field.Content>
		</Field.Field>
		{#if showcase.visibility === "shown"}
			<Field.Separator />
			<Field.Field>
				<Field.Label for="showcase-row">Showcase shows</Field.Label>
				<Choice
					id="showcase-row"
					options={showcaseOptions}
					value={showcaseOptions.some((o) => o.value === showcase.row)
						? (showcase.row ?? curated)
						: curated}
					onchange={(row) =>
						choose({ ...showcase, row: row === curated ? undefined : row })}
					class="w-full sm:w-72"
				/>
				<Field.Description>
					Curated is the first library row, following the title you rest on; any
					other row slides through itself every few seconds until you take it in
					hand.
				</Field.Description>
			</Field.Field>
		{/if}
	</Card.Content>
</Card.Root>
