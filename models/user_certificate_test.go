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

func TestDeleteUserWithAssignments(t *testing.T) {
	gone := &User{Login: "del-a", Name: "Del A", Email: "del-a@example.com"}
	kept := &User{Login: "del-b", Name: "Del B", Email: "del-b@example.com"}
	for _, u := range []*User{gone, kept} {
		if err := u.Insert(); err != nil {
			t.Fatal(err)
		}
	}
	if err := AssignCert(gone.Id, "del-laptop"); err != nil {
		t.Fatal(err)
	}
	if err := AssignCert(kept.Id, "del-phone"); err != nil {
		t.Fatal(err)
	}
	if err := DeleteUserWithAssignments(gone); err != nil {
		t.Fatal(err)
	}
	if err := (&User{Id: gone.Id}).Read("Id"); err == nil {
		t.Error("the user still exists")
	}
	if certs, _ := CertsForUser(gone.Id); len(certs) != 0 {
		t.Errorf("the deleted user still has %v", certs)
	}
	if certs, _ := CertsForUser(kept.Id); !slices.Equal(certs, []string{"del-phone"}) {
		t.Errorf("other user: got %v, want [del-phone]", certs)
	}
	// A user that no longer exists is an error, and nothing else is removed
	if err := DeleteUserWithAssignments(gone); err == nil {
		t.Error("deleting a missing user: want an error")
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
