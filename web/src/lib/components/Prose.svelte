<script lang="ts">
import type { Attachment } from "svelte/attachments";
import * as Dialog from "#lib/components/ui/dialog/index.ts";
import { onResize } from "#lib/size.ts";

// Writing held to a few lines, as the app's synopses and biographies are, with
// Read more opening the whole of it over the page rather than pushing the page
// down. It shows only where there is more. `title` names what it is about.
let {
	text,
	lines,
	title,
	class: className,
}: { text: string; lines: number; title: string; class?: string } = $props();

// Other writing is measured again, as it may fill the same lines, and closes
// Read more.
const shown = $derived(text);
let clamped = $state(false);
const measure: Attachment<HTMLParagraphElement> = (p) => {
	void shown;
	return onResize(() => {
		clamped = p.scrollHeight > p.clientHeight + 1;
	})(p);
};
let open = $derived.by(() => {
	void shown;
	return false;
});
</script>

<div class={className}>
	<p
		{@attach measure}
		class="line-clamp-(--lines) leading-relaxed whitespace-pre-line"
		style:--lines={lines}
	>
		{text}
	</p>
	{#if clamped}
		<Dialog.Root bind:open>
			<Dialog.Trigger
				class="text-ink mt-1 text-xs font-bold tracking-wide uppercase hover:underline"
			>
				Read more
			</Dialog.Trigger>
			<Dialog.Content class="max-h-[85svh] overflow-y-auto sm:max-w-2xl">
				<Dialog.Header>
					<Dialog.Title>{title}</Dialog.Title>
				</Dialog.Header>
				<p class="text-ink-2 leading-relaxed whitespace-pre-line">{text}</p>
			</Dialog.Content>
		</Dialog.Root>
	{/if}
</div>
