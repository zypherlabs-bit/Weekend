'use server';

import { revalidatePath } from 'next/cache';
import {
  freezeReleaseAction,
  signReleaseAction,
  startJobAction,
  unfreezeReleaseAction,
} from '@/app/(dashboard)/actions';

export async function handleFreezeRelease(formData: FormData) {
  await freezeReleaseAction(null, formData);
  revalidatePath('/settings');
  revalidatePath('/');
}

export async function handleUnfreezeRelease(formData: FormData) {
  await unfreezeReleaseAction(null, formData);
  revalidatePath('/settings');
  revalidatePath('/');
}

export async function handleSignRelease(formData: FormData) {
  await signReleaseAction(null, formData);
  revalidatePath('/settings');
  revalidatePath('/');
}

export async function handleStartJob(formData: FormData) {
  await startJobAction(formData);
  revalidatePath('/settings');
  revalidatePath('/');
}
