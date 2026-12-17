# Offline teacher voice · 1.2.1+4

This device-test build contains 33 lesson clips, 33 quiz questions and 29 contextual prompts. Letter IDs are stable. The six lessons whose example matches the letter name say it once. For other lessons there is a short pause between the name and the example. The source takes are user-supplied Gemini recordings. No online synthesis or keys are used at runtime.

## Editorial follow-up

The owner accepted the current recordings for testing. Before distributing publicly, confirm rights and have a native Myanmar literacy teacher review names and examples, especially က versus ဃ, စ and ဆ, and သ which sounds close to တ in the available takes. Check related quiz questions too. Compare the 32 previously flagged clips against their lesson text. Keep alternate takes and future mini-game narration outside the app. Do not treat this build as pronunciation-certified.

## On-device checks

- In airplane mode, start fresh, open a lesson and replay the letter header. Confirm that speech never stacks.
- Start tracing and pause. Check contextual guidance, slow movement and an incorrect starting point. Switch between freehand, compare and demo.
- Finish with one, two and three stars. Wait for the sticker on a first completion and the world message on a milestone. Replaying a completed letter must not announce another new sticker.
- Check the parent sound switch while speaking. Relaunch muted. Background the app mid-phrase, then return and replay manually.
- Answer correctly and incorrectly, replay the question, change tabs and relock World 2.
- CI sets KA_GYI_VOICE_PREVIEW=true to install Ka Gyi Voice separately as com.kagyi.ka_gyi.voicepreview. It has its own fresh local progress and a temporary debug certificate. Regular builds keep the existing application ID and storage.
