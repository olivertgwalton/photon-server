<script lang="ts" generics="T extends Record<'id', string>">
import ChevronLeftIcon from "@lucide/svelte/icons/chevron-left";
import ChevronRightIcon from "@lucide/svelte/icons/chevron-right";
import { WheelGesturesPlugin } from "embla-carousel-wheel-gestures";
import type { Snippet } from "svelte";
import { prefersReducedMotion } from "svelte/motion";
import type { Shape } from "#lib/artwork.ts";
import { cardRailScale } from "#lib/cardsize.svelte.ts";
import type { CarouselAPI } from "#lib/components/ui/carousel/context.ts";
import * as Carousel from "#lib/components/ui/carousel/index.ts";
import { railLimit } from "#lib/rows.ts";
import TitleCard, { type CardLike } from "./TitleCard.svelte";

// A named row of titles that goes sideways, as a carousel: dragged, swiped,
// scrolled by a trackpad or paged by its arrows, it rests on a card. Where it holds more than it
// shows (or `total` says there are more than it was given), its heading leads
// to the whole of it at `href`; a row whose `pill` is always leads there
// however much it holds. Its `cards` are TitleCards; other `items` are
// drawn by `card`, told how wide the row draws them. A row with a `current`
// card is the whole of a set the page is one of (a season, on an episode's
// page): it shows all of it, scrolled to that card. `onrest` is told of the
// card the row comes to rest on, and of one opened from it.
let {
	title,
	cards = [],
	items = [],
	card,
	shape = "poster",
	href,
	total,
	caption,
	current,
	heading,
	pill = "past_rail",
	resume = "hidden",
	onrest,
}: {
	title: string;
	cards?: CardLike[];
	items?: T[];
	card?: Snippet<[T, string]>;
	shape?: Shape;
	href?: string;
	total?: number;
	caption?: (index: number) => string | undefined;
	current?: string;
	// What the row's name is drawn as, where it is more than its words.
	heading?: Snippet;
	pill?: "past_rail" | "always";
	resume?: "shown" | "hidden";
	onrest?: (card: CardLike) => void;
} = $props();

const shown = $derived(current ? cards : cards.slice(0, railLimit));

const more = $derived.by(() => {
	switch (pill) {
		case "always":
			return href;
		case "past_rail":
			return (total ?? cards.length + items.length) > railLimit
				? href
				: undefined;
	}
});

const id = $props.id();

// Each card's width, and what its picture is asked for at.
// Each card's width at Standard, which the card size takes further.
const width = $derived(
	{
		poster:
			"[--rail-card:8rem] sm:[--rail-card:9rem] lg:[--rail-card:10rem] 2xl:[--rail-card:12rem]",
		square:
			"[--rail-card:9rem] sm:[--rail-card:10rem] lg:[--rail-card:11rem] 2xl:[--rail-card:13rem]",
		still:
			"[--rail-card:15rem] sm:[--rail-card:16rem] lg:[--rail-card:18rem] 2xl:[--rail-card:20rem]",
	}[shape],
);
const scale = $derived(cardRailScale());
// Which ways there is more to go, for the arrows.
let api = $state<CarouselAPI>();
let list = $state<HTMLDivElement | null>(null);
let back = $state(false);
let on = $state(false);

// A card's place among the row's stops: the row stops at each card until its
// end is in view, and the cards after that share the last stop.
function stop(index: number) {
	return Math.min(index, (api?.scrollSnapList().length ?? 1) - 1);
}

// Once the row has come to rest, the card at its start: a row gone through
// passes its cards, and only one it rests on is told.
function rested() {
	const card = shown[api?.selectedScrollSnap() ?? -1];
	if (card) onrest?.(card);
}

// To a card, at once for a reader who asks for less motion: the carousel
// calls that no coming to rest, so the card is told of here.
function go(index: number) {
	const still = prefersReducedMotion.current;
	api?.scrollTo(stop(index), still);
	if (still) rested();
}

$effect(() => {
	const row = api;
	if (!row) return;
	const measure = () => {
		back = row.canScrollPrev();
		on = row.canScrollNext();
	};
	row.on("select", measure).on("reInit", measure).on("settle", rested);
	measure();
	return () =>
		row.off("select", measure).off("reInit", measure).off("settle", rested);
});

// Each new set of cards starts at the row's start, or at the page's own card
// where it has one. The carousel learns of new cards only after this runs, so
// it is told to count its stops again first: a longer set's card may be past
// the last of the old ones.
const ids = $derived([...shown, ...items].map((c) => c.id).join());
$effect(() => {
	void ids;
	api?.reInit();
	api?.scrollTo(
		stop(current ? shown.findIndex((c) => c.id === current) : 0),
		true,
	);
});

// A page at a time, as Plex Web's and Jellyfin's rows go: one card fewer than
// are in view, so the card cut at the edge is the first one shown.
function page(direction: 1 | -1) {
	if (!api) return;
	const by = Math.max(1, api.slidesInView().length - 1);
	go(Math.max(0, api.selectedScrollSnap() + direction * by));
}

// Left and Right step from card to card, as a row goes on a TV: the next
// card's link takes focus, and the row goes to it. Heard on the list, from
// the links in it. The row is moved here rather than by the focus, which
// would scroll the carousel's window instead of the carousel.
function step(event: KeyboardEvent) {
	const by = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
	if (!by || !list) return;
	const cards = [...list.children];
	const at = cards.findIndex((li) => li.contains(document.activeElement));
	const next = cards[at + by]?.querySelector<HTMLElement>("a, button");
	if (at < 0 || !next) return;
	event.preventDefault();
	next.focus({ preventScroll: true });
	go(at + by);
}

// Safari gives a link it is clicked on no focus (it focuses the page's main
// instead), so there would be no card to step from: a card clicked takes
// focus, as it does in Chrome. On click, after Safari has moved it to main.
function hold(event: MouseEvent) {
	if (!(event.target instanceof Element)) return;
	const link = event.target.closest<HTMLElement>("a, button");
	link?.focus({ preventScroll: true });
	const at = [...(list?.children ?? [])].findIndex((li) =>
		li.contains(event.target as Node),
	);
	if (shown[at]) onrest?.(shown[at]);
}

const sizes = $derived(
	{
		poster: [
			["(min-width: 1536px) ", 12],
			["(min-width: 1024px) ", 10],
			["", 9],
		],
		square: [
			["(min-width: 1536px) ", 13],
			["(min-width: 1024px) ", 11],
			["", 10],
		],
		still: [
			["(min-width: 1536px) ", 20],
			["(min-width: 1024px) ", 18],
			["", 16],
		],
	}[shape]
		.map(([when, rem]) => `${when}${(rem as number) * scale}rem`)
		.join(", "),
);
</script>

{#snippet arrow(direction: 1 | -1, label: string, enabled: boolean)}
	<button
		type="button"
		onclick={() => page(direction)}
		disabled={!enabled}
		class="text-ink ring-line-strong hover:bg-raise focus-visible:outline-signal grid size-8 place-items-center rounded-full bg-white/6 ring-1 transition-[background-color,opacity] duration-200 disabled:opacity-35 disabled:hover:bg-white/6"
	>
		{#if direction < 0}
			<ChevronLeftIcon class="size-4" aria-hidden="true" />
		{:else}
			<ChevronRightIcon class="size-4" aria-hidden="true" />
		{/if}
		<span class="sr-only">{label} {title}</span>
	</button>
{/snippet}

{#snippet slot(body: Snippet)}
	<!-- A slide's padding is the gap between cards, as the carousel measures
		its slides, and the last one's is the room after the row. -->
	<Carousel.Item
		class="box-content w-[calc(var(--rail-card)*var(--rail-scale))] basis-auto ps-3 last:pe-3 {width}"
	>
		{@render body()}
	</Carousel.Item>
{/snippet}

<!-- min-w-0: in a grid or flex row, the cards would otherwise widen the page.
	The row's window reaches a little past the page's column on each side and
	its list is padded above and below, which holds a card's focus ring. The
	list is not positioned: the carousel measures it and its slides from the
	same ancestor, and would stop each card short by the difference. -->
<Carousel.Root
	aria-labelledby={id}
	class="min-w-0"
	opts={{ align: "start", skipSnaps: true }}
	plugins={[WheelGesturesPlugin()]}
	setApi={(a) => {
		api = a;
	}}
>
	<!-- A row's name is set as every other section's on a page; the pill is
		for a row that holds more than it shows, or that always has one. Its
		arrows sit together at the other end of the line, over the row rather
		than on its cards. -->
	<div class="mb-3 flex items-center justify-between gap-3">
		<h2 {id} class="heading">
			{#if more}
				<a
					href={more}
					class="hover:text-ink inline-flex items-center gap-1 rounded-full bg-white/6 py-1 pr-2 pl-3 transition-colors duration-200 hover:bg-white/12"
				>
					{title}
					<ChevronRightIcon class="size-4" aria-hidden="true" />
					<span class="sr-only">View all</span>
				</a>
			{:else if heading}
				{@render heading()}
			{:else}
				{title}
			{/if}
		</h2>
		{#if back || on}
			<div class="hidden gap-2 pointer-fine:flex">
				{@render arrow(-1, "Previous in", back)}
				{@render arrow(1, "Next in", on)}
			</div>
		{/if}
	</div>
	<div class="-mx-3">
		<!-- Picking another of the set the page is one of is moving within it, so
			the page keeps its scroll and the picked card its focus, rather than
			both going back to the top. -->
		<Carousel.Content
			bind:ref={list}
			style="--rail-scale: {scale}"
			data-sveltekit-reset={current ? false : undefined}
			onkeydown={step}
			onclick={hold}
			class="ms-0 py-2"
		>
			{#each shown as c, i (c.id)}
				{#snippet body()}
					<TitleCard
						card={c}
						{shape}
						{sizes}
						caption={caption?.(i)}
						current={c.id === current}
						{resume}
					/>
				{/snippet}
				{@render slot(body)}
			{/each}
			{#if card}
				{#each items.slice(0, railLimit) as item (item.id)}
					{#snippet body()}
						{@render card(item, sizes)}
					{/snippet}
					{@render slot(body)}
				{/each}
			{/if}
		</Carousel.Content>
	</div>
</Carousel.Root>
