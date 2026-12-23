<script lang="ts">
import RotateCcwIcon from "@lucide/svelte/icons/rotate-ccw";
import { act } from "#lib/act.ts";
import { client } from "#lib/api/client.ts";
import { problemMessage } from "#lib/api/problem.ts";
import type { components } from "#lib/api/schema.d.ts";
import { artworkURL } from "#lib/artwork.ts";
import { Button } from "#lib/components/ui/button/index.ts";
import * as Tabs from "#lib/components/ui/tabs/index.ts";

const api = client();

type Schemas = components["schemas"];
type Kind = Schemas["ArtworkKind"];

// Choosing a title's pictures from what its providers have, or uploading the
// admin's own, as Jellyfin's Edit Images and Plex's poster chooser do. A
// choice holds through every refresh until it is reset.
let { title }: { title: Schemas["TitlePage"] } = $props();

const kinds: { kind: Kind; label: string; shape: string; width: number }[] = [
	{ kind: "poster", label: "Poster", shape: "aspect-2/3", width: 240 },
	{ kind: "backdrop", label: "Backdrop", shape: "aspect-video", width: 480 },
	{ kind: "thumb", label: "Still", shape: "aspect-video", width: 480 },
	{ kind: "logo", label: "Logo", shape: "aspect-5/2", width: 480 },
	{ kind: "banner", label: "Banner", shape: "aspect-27/5", width: 640 },
];

let kind = $state<Kind>("poster");
const current = $derived(kinds.find((k) => k.kind === kind) ?? kinds[0]);

function ask(of: Kind) {
	return api.GET("/api/v1/admin/titles/{id}/artwork/candidates", {
		params: { path: { id: title.id }, query: { kind: of } },
	});
}
// The providers' pictures of the kind shown, asked again as the kind
// changes, and after a choice refused: a refresh in between listed them
// afresh, so what is there now is shown.
let listed = $derived(ask(kind));

async function choose(id: string) {
	const chosen = await act(
		api.PUT("/api/v1/admin/titles/{id}/artwork/{artwork}", {
			params: { path: { id: title.id, artwork: kind } },
			body: { id },
		}),
		"Chosen.",
	);
	if (!chosen) listed = ask(kind);
}

let input = $state<HTMLInputElement>();

// The picture goes up as it is; the server says whether it is one it keeps.
async function upload() {
	const file = input?.files?.[0];
	if (!file || !input) return;
	const sent = fetch(`/api/v1/admin/titles/${title.id}/artwork/${kind}`, {
		method: "POST",
		body: file,
	}).then(async (answer) =>
		answer.ok ? {} : { error: await answer.json().catch(() => ({})) },
	);
	await act(sent, "Uploaded.");
	input.value = "";
}

const reset = () =>
	act(
		api.DELETE("/api/v1/admin/titles/{id}/artwork/{artwork}", {
			params: { path: { id: title.id, artwork: kind } },
		}),
		`Reset to the sources' ${current.label.toLowerCase()}.`,
	);
</script>

<!-- The tab picked shows at once; its pictures follow when they come. -->
<Tabs.Root value={$state.eager(kind)} onValueChange={(k) => (kind = k as Kind)}>
	<Tabs.List>
		{#each kinds as k (k.kind)}
			<Tabs.Trigger value={k.kind}>{k.label}</Tabs.Trigger>
		{/each}
	</Tabs.List>
	<Tabs.Content value={$state.eager(kind)} class="grid gap-4 pt-2">
		<svelte:boundary>
			{const { data, error } = $derived(await listed)}
			{#if !data}
				<p role="alert" class="text-destructive text-sm">
					{problemMessage(error)}
				</p>
			{:else if data.items.length}
				<!-- Another kind's pictures stay, dimmed, until its own come. -->
				<ul
					aria-busy={$effect.pending() > 0}
					class={[
						"grid gap-3 transition-opacity",
						$effect.pending() && "opacity-60",
						kind === "poster"
							? "grid-cols-3 sm:grid-cols-4 lg:grid-cols-6"
							: "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3",
					]}
				>
					{#each data.items as candidate (candidate.id)}
						<li>
							<button
								type="button"
								onclick={() => choose(candidate.id)}
								aria-pressed={candidate.chosen}
								class={[
									"bg-ground group block w-full overflow-hidden rounded-lg ring-2 outline-none focus-visible:ring-signal",
									candidate.chosen
										? "ring-signal"
										: "hover:ring-line-strong ring-transparent",
								]}
							>
								<img
									src={artworkURL(candidate.id, current.width)}
									alt="{current.label} from {candidate.source}{candidate.language
										? `, ${candidate.language}`
										: ""}"
									loading="lazy"
									class={["w-full object-contain", current.shape]}
								>
								<span class="text-ink-3 block px-2 py-1 text-left text-xs">
									{candidate.source}{candidate.language
										? ` · ${candidate.language}`
										: ""}
									{candidate.width && candidate.height
										? ` · ${candidate.width}×${candidate.height}`
										: ""}
									{candidate.chosen ? " · chosen" : ""}
								</span>
							</button>
						</li>
					{/each}
				</ul>
				<!-- Only a picture the admin chose or sent has anything to reset. -->
				{#if data.items.some((c) => c.chosen)}
					<Button
						variant="ghost"
						size="sm"
						class="justify-self-start"
						onclick={reset}
					>
						<RotateCcwIcon class="size-4" />
						Reset to the sources' {current.label.toLowerCase()}
					</Button>
				{/if}
			{:else}
				<p class="text-ink-3 text-sm">
					The providers have no {current.label.toLowerCase()} for this title.
				</p>
			{/if}
			{#snippet pending()}
				<p class="text-ink-3 text-sm">Asking the providers…</p>
			{/snippet}
		</svelte:boundary>
		<div class="flex flex-wrap gap-2">
			<Button variant="outline" onclick={() => input?.click()}>
				Upload a {current.label.toLowerCase()}
			</Button>
			<input
				bind:this={input}
				type="file"
				accept="image/jpeg,image/png,image/gif,image/webp"
				class="sr-only"
				tabindex="-1"
				aria-label="{current.label} to upload"
				onchange={upload}
			>
		</div>
	</Tabs.Content>
</Tabs.Root>
