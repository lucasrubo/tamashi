import { redirect } from 'next/navigation';

// O feedback mudou para dentro do Backlog.
export default function FeedbackAntigo() {
  redirect('/admin/backlog/feedback');
}
