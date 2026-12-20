package models

import (
	"slices"
	"testing"
)

func TestDeletedUserIdIsNotReused(t *testing.T) {
	first := &User{Login: "reuse-a", Name: "Reuse A", Email: "reuse-a@example.com"}
	if err := first.Insert(); err != nil {
		t.Fatal(err)
	}
	if err := first.Delete(); err != nil {
		t.Fatal(err)
	}
	second := &User{Login: "reuse-b", Name: "Reuse B", Email: "reuse-b@example.com"}
	if err := second.Insert(); err != nil {
		t.Fatal(err)
	}
	if second.Id <= first.Id {
		t.Errorf("new user got id %d, the deleted user had %d", second.Id, first.Id)
	}
}

func TestRemoveUserAssignments(t *testing.T) {
	if err := AssignCert(9001, "ua-laptop"); err != nil {
		t.Fatal(err)
	}
	if err := AssignCert(9002, "ua-phone"); err != nil {
		t.Fatal(err)
	}
	if err := RemoveUserAssignments(9001); err != nil {
		t.Fatal(err)
	}
	if certs, _ := CertsForUser(9001); len(certs) != 0 {
		t.Errorf("user 9001 still has %v", certs)
	}
	if certs, _ := CertsForUser(9002); !slices.Equal(certs, []string{"ua-phone"}) {
		t.Errorf("user 9002: got %v, want [ua-phone]", certs)
	}
}

func TestRemoveOrphanAssignments(t *testing.T) {
	owner := &User{Login: "orphan-owner", Name: "Orphan Owner", Email: "orphan-owner@example.com"}
	if err := owner.Insert(); err != nil {
		t.Fatal(err)
	}
	if err := AssignCert(owner.Id, "orphan-kept"); err != nil {
		t.Fatal(err)
	}
	if err := AssignCert(owner.Id+1000, "orphan-gone"); err != nil {
		t.Fatal(err)
	}
	if _, err := RemoveOrphanAssignments(); err != nil {
		t.Fatal(err)
	}
	assigned, _ := AllAssignedCerts()
	if !slices.Contains(assigned, "orphan-kept") {
		t.Errorf("the certificate of an existing user was removed: %v", assigned)
	}
	if slices.Contains(assigned, "orphan-gone") {
		t.Errorf("the certificate of a missing user was kept: %v", assigned)
	}
}
