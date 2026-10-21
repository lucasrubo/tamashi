import Image from 'next/image';
import Link from 'next/link';

// Um recurso da home: um quadro do filme do hero (a ilha atual, sempre no mesmo enquadramento),
// o nome e uma linha. O card inteiro é o link, para o alvo de toque ser grande.
export function FeatureCard({ title, text, href, image }: { title: string; text: string; href: string; image: string }) {
  return (
    <article className="w-[80%] shrink-0 snap-start sm:w-[45%] md:w-auto">
      <Link href={href} className="group block rounded-island focus-visible:outline-offset-4">
        <Image
          src={image} alt="" width={960} height={540}
          className="aspect-video w-full rounded-island bg-surface object-cover ring-1 ring-island-edge transition-[filter] group-hover:brightness-110"
        />
        <h3 className="mt-5 text-title font-semibold group-hover:text-accent">{title}</h3>
        <p className="mt-1.5 text-muted">{text}</p>
      </Link>
    </article>
  );
}
