/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 *
 * (c) ZeroTier, Inc.
 * https://www.zerotier.com/
 */

/*
 * Lock-based implementations of GCC's out-of-line 8-byte atomic helpers.
 *
 * 32-bit targets without 64-bit atomic instructions (e.g. powerpc) make GCC
 * emit calls such as __atomic_load_8 / __atomic_fetch_add_8 for
 * std::atomic<uint64_t>. Most systems answer those from libatomic; NetBSD
 * builds no libatomic at all (its libc only provides the NetBSD atomic_ops(3)
 * API), so such references fail to link. osdep/CMakeLists.txt probes for
 * exactly that and compiles this file only when the probe fails.
 *
 * A shared pool of mutexes keyed by the (8-byte-aligned) address provides
 * atomicity. Lock/unlock full barriers satisfy every memory model, so the
 * model and weak parameters are accepted and ignored.
 */

#include <stdint.h>
#include <pthread.h>

#define ATOMIC8_LOCK_COUNT 16

static pthread_mutex_t s_locks[ATOMIC8_LOCK_COUNT] = {
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
	PTHREAD_MUTEX_INITIALIZER, PTHREAD_MUTEX_INITIALIZER,
};

static pthread_mutex_t *lock_for(const volatile void *p)
{
	return &s_locks[((uintptr_t)p >> 3) & (ATOMIC8_LOCK_COUNT - 1)];
}

uint64_t __atomic_load_8(const volatile void *ptr, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t v;
	pthread_mutex_lock(m);
	v = *(const volatile uint64_t *)ptr;
	pthread_mutex_unlock(m);
	return v;
}

void __atomic_store_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	pthread_mutex_lock(m);
	*(volatile uint64_t *)ptr = val;
	pthread_mutex_unlock(m);
}

uint64_t __atomic_exchange_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = val;
	pthread_mutex_unlock(m);
	return old;
}

_Bool __atomic_compare_exchange_8(volatile void *ptr, void *expected, uint64_t desired,
	_Bool weak, int success_smodel, int failure_smodel)
{
	(void)weak; (void)success_smodel; (void)failure_smodel;
	pthread_mutex_t *m = lock_for(ptr);
	_Bool ret;
	pthread_mutex_lock(m);
	uint64_t cur = *(volatile uint64_t *)ptr;
	if (cur == *(uint64_t *)expected) {
		*(volatile uint64_t *)ptr = desired;
		ret = 1;
	} else {
		*(uint64_t *)expected = cur;
		ret = 0;
	}
	pthread_mutex_unlock(m);
	return ret;
}

uint64_t __atomic_fetch_add_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = old + val;
	pthread_mutex_unlock(m);
	return old;
}

uint64_t __atomic_fetch_sub_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = old - val;
	pthread_mutex_unlock(m);
	return old;
}

uint64_t __atomic_fetch_and_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = old & val;
	pthread_mutex_unlock(m);
	return old;
}

uint64_t __atomic_fetch_or_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = old | val;
	pthread_mutex_unlock(m);
	return old;
}

uint64_t __atomic_fetch_xor_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = old ^ val;
	pthread_mutex_unlock(m);
	return old;
}

uint64_t __atomic_fetch_nand_8(volatile void *ptr, uint64_t val, int smodel)
{
	(void)smodel;
	pthread_mutex_t *m = lock_for(ptr);
	uint64_t old;
	pthread_mutex_lock(m);
	old = *(volatile uint64_t *)ptr;
	*(volatile uint64_t *)ptr = ~(old & val);
	pthread_mutex_unlock(m);
	return old;
}
