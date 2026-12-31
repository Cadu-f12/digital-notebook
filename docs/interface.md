# User Interface and Visual References

Caderno Digital is designed for Android phones in portrait orientation. Use Brazilian Portuguese for all interface text. Display amounts in BRL and dates in Brazilian format. Pair employee colors with visible names or abbreviations. Adjust the rendered color to achieve a contrast ratio of at least 4.5:1 for normal text while preserving the stored color. [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view)

| Flow | Expected behavior |
| --- | --- |
| Authentication | Keep data and navigation gated until the session is authorized. Show the full UID with a copy control and **Verificar autorização** both while awaiting first-access authorization and when access is denied. Show **Autorização negada** when the authorization record has `enabled: false`. Open **Registros** directly after approval. |
| Sales ledger | Show a daily ledger with a column for each payment method. Dragging a header reorders columns locally. Dragging a sale can move it to an active payment method. Tapping an empty cell opens **Nova venda** with that method selected. Tapping an existing sale opens **Detalhes da venda**. |
| Create and edit a sale | The bottom bar contains **Registros**, **Adicionar**, and **Relatórios**. **Adicionar** opens **Nova venda** with the linked employee shown in a read-only field. Editing reuses the form, preserves the original employee, and allows date corrections. |
| Delete a sale | Show **Excluir venda?** with a sale summary. Only **Sim, excluir** initiates deletion. Selecting **Não**, using the close button, or dismissing the dialog preserves the sale. |
| Reports and calculations | Show totals by period, filters by employee, and a breakdown by payment method. Show gross sales, the operation fee, and net sales according to configuration. For commission and daily pay, allow nonconsecutive dates and a daily pay amount for each date. |
| Sync and connectivity | Distinguish locally saved sales from synchronized sales. Label totals that rely on cached or pending data **Parciais**. Explain when the selected period is unavailable offline. |

Before implementing a flow, consult the written requirement and the current visual reference table in `requirements.md`. The table includes current screenshots with names ending in `-current` or `-approved` and also lists valid files with other names. For commission and daily pay, follow ID-05 and ID-05.1 and the interactive prototype. Use historical calculator screenshots for context and exclude the prototype's external simulation controls from the app. [Screenshots](https://drive.google.com/drive/folders/19IG6QYFzWBMzNYvXNX8WQ8VYLXrsDOy7) · [Interactive prototype](https://caderno-digital-vendas-mvp.neatspool16384.chatgpt.site)

Run `flutter run` on Android to open the app with Firebase authentication. To open the interactive preview, run `flutter run -t lib/authentication_preview.dart`. Use **Pendente**, **Acesso negado**, and **Sem conexão** to switch scenarios. The preview uses a sample UID and simulates verification locally.

After approval, **Registros** shows the shared ledger for the selected day. **Alterar data** opens the single-day calendar. A long press on a payment-method header reorders its column on this installation, and a tap on the sale information opens **Detalhes da venda**. **Adicionar**, **Relatórios**, empty-cell shortcuts, and edit and delete controls are disabled until their flows are available. Moving sales between payment methods is also pending.
