import { WaitlistForm } from '@/components/WaitlistForm';
import { IslandLoop } from '@/components/IslandDemo';
import { ShortcutDemo } from '@/components/ShortcutDemo';
import { DemoVideo } from '@/components/DemoVideo';

export default function Home() {
  return (
    <div className="p-8">
      Tamashi
      <WaitlistForm />
      <IslandLoop scenes={[{ expanded: false }, { expanded: true, tab: 'Apps' }, { expanded: true, tab: 'Pesquisa' }]} />
      <ShortcutDemo keys={['Win']} result={{ expanded: true, tab: 'Apps' }} />
      <DemoVideo take="hero" fallback={<p>fallback ok</p>} />
    </div>
  );
}
