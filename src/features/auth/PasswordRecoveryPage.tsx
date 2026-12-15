import { FormEvent, useState } from 'react';
import { ArrowRight, Check, CheckCircle2, Eye, EyeOff, KeyRound, LockKeyhole, ShieldCheck, Sparkles } from 'lucide-react';
import { supabase } from '../../lib/supabase';

export function PasswordRecoveryPage() {
  const [password, setPassword] = useState('');
  const [confirmation, setConfirmation] = useState('');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [pending, setPending] = useState(false);
  const [completed, setCompleted] = useState(false);
  const [showPasswords, setShowPasswords] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!supabase) return;
    setError('');
    setMessage('');
    if (password.length < 6) {
      setError('Password minimal 6 karakter.');
      return;
    }
    if (password !== confirmation) {
      setError('Konfirmasi password belum sama.');
      return;
    }
    setPending(true);
    const { error: updateError } = await supabase.auth.updateUser({ password });
    setPending(false);
    if (updateError) {
      setError(updateError.message);
      return;
    }
    setPassword('');
    setConfirmation('');
    setCompleted(true);
    setMessage('Password berhasil diperbarui. Sesi pemulihan ini sudah selesai.');
  }

  async function returnToLogin() {
    await supabase?.auth.signOut();
    window.history.replaceState({}, '', '/');
  }

  return <main className="auth-page recovery-page"><div className="auth-shell recovery-shell">
    <section className="auth-hero recovery-hero" aria-label="Pemulihan akun Meowku">
      <div className="auth-brand"><span className="auth-brand-mark"><img src="/UI/Meowku_Logo_Kucing_Jam_Transparent.webp" alt="" /></span><strong>Meowku</strong><span className="auth-brand-dot" aria-hidden="true" /></div>
      <div className="auth-hero-kicker"><Sparkles size={14} aria-hidden="true" /> AKUNMU TETAP TERJAGA</div>
      <h2>Password baru, lanjut lagi.</h2>
      <p className="auth-hero-copy">Buat kunci baru yang mudah kamu ingat, lalu kembali merawat rutinitas si meong tanpa ribet.</p>
      <div className="auth-hero-points" aria-label="Keamanan pemulihan"><span><Check size={15} aria-hidden="true" /> Sesi reset tervalidasi</span><span><Check size={15} aria-hidden="true" /> Password tersimpan aman</span></div>
      <div className="auth-hero-note"><span className="auth-hero-note-icon"><KeyRound size={16} aria-hidden="true" /></span><span><strong>Satu langkah terakhir.</strong><small>Setelah disimpan, kamu bisa masuk dengan password baru.</small></span></div>
      <img className="auth-hero-art" src="/illustrations/meowku-checklist-cat.webp" alt="Kucing Meowku membawa checklist" />
    </section>
    <form className="auth-card recovery-card" onSubmit={submit}>
      <div className="auth-card-topline"><span className="auth-card-topline-icon"><ShieldCheck size={15} aria-hidden="true" /></span><span>Pemulihan akun</span><span className="auth-card-topline-status"><i aria-hidden="true" /> terlindungi</span></div>
      <div className="auth-card-heading"><p className="eyebrow">LANGKAH TERAKHIR</p><h1>{completed ? 'Password sudah diganti' : 'Buat password baru'}</h1><p>{completed ? 'Simpan catatan ini baik-baik. Kamu siap kembali masuk ke Meowku.' : 'Gunakan minimal 6 karakter dan pastikan kedua kolomnya sama.'}</p></div>
      {!completed && <div className="auth-fields">
        <label><span className="auth-label-row"><span>Password baru</span><small>Minimal 6 karakter</small></span><span className="auth-input-wrap"><LockKeyhole size={17} aria-hidden="true" /><input aria-label="Password baru" autoComplete="new-password" type={showPasswords ? 'text' : 'password'} placeholder="Masukkan password baru" minLength={6} required value={password} onChange={(event) => setPassword(event.target.value)} /><button className="auth-password-toggle" type="button" aria-label={showPasswords ? 'Sembunyikan password' : 'Tampilkan password'} onClick={() => setShowPasswords((current) => !current)}>{showPasswords ? <EyeOff size={17} aria-hidden="true" /> : <Eye size={17} aria-hidden="true" />}</button></span></label>
        <label><span className="auth-label-row"><span>Ulangi password</span><small>Harus sama persis</small></span><span className="auth-input-wrap"><LockKeyhole size={17} aria-hidden="true" /><input aria-label="Ulangi password" autoComplete="new-password" type={showPasswords ? 'text' : 'password'} placeholder="Ketik ulang password" minLength={6} required value={confirmation} onChange={(event) => setConfirmation(event.target.value)} /></span></label>
      </div>}
      {error && <div className="auth-error" role="alert">{error}</div>}
      {message && <div className="auth-message recovery-success" role="status"><CheckCircle2 size={16} aria-hidden="true" />{message}</div>}
      {completed ? <button type="button" className="primary auth-submit" onClick={() => void returnToLogin()}><span>Kembali ke masuk</span><ArrowRight size={18} aria-hidden="true" /></button> : <button type="submit" className="primary auth-submit" disabled={pending}><span>{pending ? 'Menyimpan...' : 'Simpan password baru'}</span><ArrowRight size={18} aria-hidden="true" /></button>}
      <p className="auth-privacy-note"><span className="auth-privacy-dot" aria-hidden="true" /> Jangan bagikan password kepada siapa pun.</p>
    </form>
  </div></main>;
}
