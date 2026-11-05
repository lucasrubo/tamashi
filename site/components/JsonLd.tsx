// Dados estruturados (schema.org) num <script type="application/ld+json">.
// O < escapado impede que um texto feche a tag script.
export function JsonLd({ data }: { data: object }) {
  return <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, '\\u003c') }} />;
}
