<script lang="ts">
	import emblaCarouselSvelte from "embla-carousel-svelte";
	import { fromAction } from "svelte/attachments";
	import { on } from "svelte/events";
	import { cn, type WithElementRef } from "#lib/utils.ts";
	import { getEmblaContext } from "./context.ts";
	import type { HTMLAttributes } from "svelte/elements";

	let {
		ref = $bindable(null),
		class: className,
		children,
		...restProps
	}: WithElementRef<HTMLAttributes<HTMLDivElement>> = $props();

	const emblaCtx = getEmblaContext("<Carousel.Content/>");
</script>

<div
	data-slot="carousel-content"
	class="overflow-hidden"
	{@attach (node) =>
		on(node, "emblaInit", (event) => {
			if (event instanceof CustomEvent) emblaCtx.onInit(event);
		})}
	{@attach fromAction(emblaCarouselSvelte, () => ({
		options: {
			container: "[data-embla-container]",
			slides: "[data-embla-slide]",
			...emblaCtx.options,
			axis: emblaCtx.orientation === "horizontal" ? ("x" as const) : ("y" as const),
		},
		plugins: emblaCtx.plugins ?? [],
	}))}
>
	<div
		bind:this={ref}
		class={cn(
			"flex",
			emblaCtx.orientation === "horizontal" ? "-ms-4" : "-mt-4 flex-col",
			className
		)}
		data-embla-container=""
		{...restProps}
	>
		{@render children?.()}
	</div>
</div>
